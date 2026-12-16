## Derivative related code

"""
    D(f)

Function interface to `ForwardDiff.derivative`.

A method for `adjoint` for functions dispatches to `D`, so that the notation `f'` can be used to take the derivative of a function. (This is type piracy.)
"""
function D(f, n::Int=1)
    n < 0 && throw(ArgumentError("n is a non-negative integer"))
    n == 0 && return f
    n == 1 && return t -> ForwardDiff.derivative(f, float(t))
    D(D(f), n-1)
end

## Create r' to mean the derivative for functions
## warning, this would be odd for [sin, cos]' as
## is it [sin', cos'] or the transpose...
Base.adjoint(r::Function) = D(r)


## -----
"""
    tangent(f::Function, c)

Returns a function describing the tangent line to the graph of `f` at `x=c`.

Example. Where does the tangent line intersect the y axis?
```
f(x) = sin(x)
tl = tangent(f, pi/4)  # or tl(x) = tangent(f, pi/3)(x) to use a generic function
tl(0)
```

Uses the automatic derivative of `f` to find the slope of the tangent line at `x=c`.

"""
tangent(f,c) = TangentLine(f,c)

struct TangentLine{F,R} <: Function
    f::F
    c::R
end

function Base.show(io::IO,  ::MIME"text/plain", T::TangentLine{F,R})  where {F, R}
    print(io, "Function of `x` to compute the tangent line of `f` at `c`:\n",
          "\tf(c) + f'(c) * (x-c)")
end


(F::TangentLine)(x) = begin
    f,c = F.f, F.c
    f(c) + f'(c) * (x-c)
end


## ===== secant line =====

"""
    secant(f::Function, a, b)

Returns a function describing the secant line to the graph of `f` at `x=a` and `x=b`.

Example. Where does the secant line intersect the `y` axis?

```
f(x) = sin(x)
a, b = pi/4, pi/3
sl = secant(f, a, b)  # or sl(x) = secant(f, a, b)(x) to use a generic function
sl(0)
```


"""
secant(f, a, b) = SecantLine(f, a, b)

struct SecantLine{F,R,S} <: Function
    f::F
    a::R
    b::S
end

function Base.show(io::IO,  ::MIME"text/plain", T::SecantLine{F,R,S})  where {F, R,S}
    print(io, "Function of `x` to compute the secant line of `f` between `a` and `b`:\n",
          "\tf(a) + ((f(b)-f(a)) / (b-a)  * (x-a)"
          )
end


(F::SecantLine)(x) = begin
    f,a,b = F.f, F.a, F.b
    m = (f(b) - f(a)) / (b - a)
    f(a) + m * (x-a)
end



## ===== sign_chart =====

function _is_f_approx_0(f, x, atol, rtol)
    tol = min(abs(x)*rtol, atol)
    abs(f) ≤ tol
end

# Values of `x` in `[a,b]` where `f` is not finite, but is defined nearby.
# An isolated point like `0` for `sin(x)/x` gives no hint of itself at other
# values of `x`, so can only be found by trying it. We try "nice" numbers
# (fractions with small denominators, decimals to 2 places, simple multiples
# of pi), the endpoints, and the midpoints between the points in `pts`.
function _isolated_points(f, a, b, pts=(a,b))
    a, b = float(a), float(b)
    (isfinite(a) && isfinite(b) && a < b) || return Float64[]
    value(x) = try
        float(f(x))
    catch err
        err isa DomainError || rethrow()
        nothing
    end
    known(x) = (y = value(x); !isnothing(y) && !isnan(y))

    xs = Float64[a, b]
    append!(xs, (u/2 + v/2 for (u,v) in zip(pts[1:end-1], pts[2:end])))
    for (c, ds) in ((1, (1:10..., 100)), (pi, (1, 2, 3, 4, 6)))
        for d in ds
            (b - a) * d / c > 2000 && continue
            append!(xs, (c * n / d for n in ceil(a * d / c):floor(b * d / c)))
        end
    end
    filter!(x -> a <= x <= b, xs)
    unique!(sort!(xs))

    h = (b - a) * 1e-5
    filter!(xs) do x
        y = value(x)
        !isnothing(y) && !isfinite(y) &&
            (x - h < a || known(x - h)) && (x + h > b || known(x + h))
    end
end

"""
    sign_chart(f, a, b; style=:scaled, digits=3, atol=1e-6)

Create a sign chart for `f` over `[a,b]`. Numerically identifies values of `x` where `f` is `0`, infinite, or undefined, and the sign of `f` between these values.

* `style`: how to show the chart, one of
    - `:scaled`: a number line with values placed *approximately* to scale. Nearby values are spread apart to be readable. If there are too many values to fit on one line, they are evenly spaced. (The default)
    - `:linear`: a number line with evenly spaced values
    - `:tuples`: a collection of named tuples, each with an identified value and the corresponding sign change
* `digits`: for the number lines, how many decimal places to display. More are used if needed to distinguish values.
* `atol`: tolerance used to disambiguate numerically found values.

Above the number line are the signs of `f` between the values and, over each value, one of `0` (a zero), `∞` (`f` is infinite), or `×` (`f` is undefined). A `?` means the sign could not be determined.

For any style, the result can be indexed or iterated over to get the named tuples.

# Example

```
julia> f(x) = x*(x-1)/(x-8);

julia> sign_chart(f, -2, 10)
        -     0 +  0                 -                  ∞    +
   ├──────────┼────┼────────────────────────────────────┼──────────┤
 -2.0        0.0  1.0                                  8.0       10.0

julia> sign_chart(f, -2, 10; style=:linear)
           -       0       +       0       -       ∞       +
   ├───────────────┼───────────────┼───────────────┼───────────────┤
 -2.0             0.0             1.0             8.0            10.0

julia> sign_chart(f, -2, 10; style=:tuples)
3-element Vector{NamedTuple{(:zero_oo_NaN, :sign_change)}}:
 (zero_oo_NaN = 0.0, sign_change = - to +)
 (zero_oo_NaN = 1.0, sign_change = + to -)
 (zero_oo_NaN = 8.0, sign_change = - to +)
```

!!! note "Warning"
    This uses `find_zeros` to find zeros of `f` and `x -> 1/f(x)`. The `find_zeros` function is a heuristic and can miss answers.
    Isolated points where `f` is undefined, such as `0` for `sin(x)/x`, are only found if they are simple numbers (e.g., `0`, `1/3`, `0.25`, or `pi/2`) or are midway between other identified points.

"""
function sign_chart(f, a, b; style=:scaled, digits=3, atol=1e-6)
    style === :tuples && return _sign_chart(f, a, b; atol)
    SignChart(f, a, b; style, digits, atol)
end

# the named tuples, or a string if there are none
function _sign_chart(f, a, b; atol=1e-6)
    pm(a,b) = begin
        fa, fb = f(a), f(b)
        fa < 0 && fb < 0 && return MM()
        fa < 0 && fb > 0 && return MP()
        fa > 0 && fb < 0 && return PM()
        fa > 0 && fb > 0 && return PP()
        ZZ()
    end

    pm(x) = x < 0 ? "-" : x > 0 ? "+" : "0"
    rnd(x) = round(x, sigdigits=12)
    summarize(f,cp,d) = (zero_oo_NaN = rnd(cp), sign_change = pm(cp-d, cp+d))

    # zeros of f
    zs = find_zeros(f, (a, b))

    azero, bzero = nothing, nothing
    if !isempty(zs) && first(zs) ≈ a
        popfirst!(zs)
        azero = a
    end
    if !isempty(zs) && last(zs) ≈ b
        pop!(zs)
        bzero = b
    end

    # zeros of x -> 1 / f(x)
    pts = vcat(a, zs, b)
    for (u,v) ∈ zip(pts[1:end-1], pts[2:end])
        zs′ = find_zeros(x -> 1/f(x), (u, v))
        for z′ ∈ zs′
            flag = false
            for z ∈ zs
                if isapprox(z′, z, atol=atol)
                    flag = true
                    break
                end
            end
            !flag && (push!(zs, z′); sort!(zs))
        end
    end

    # isolated points where f is undefined (or infinite)
    for z′ ∈ _isolated_points(f, a, b, vcat(a, zs, b))
        any(z -> isapprox(z′, z, atol=atol), zs) || push!(zs, z′)
    end
    sort!(zs)

    ainf, binf = nothing, nothing
    if !isempty(zs) && first(zs) ≈ a
        popfirst!(zs)
        ainf = a
    end
    if !isempty(zs) && last(zs) ≈ b
        pop!(zs)
        binf = b
    end

    if isempty(zs) && isnan(something(azero, ainf, bzero, binf, NaN))
	fc = f(a + (b-a)/2)
	return "No sign change, always " * (fc > 0 ? "positive" : iszero(fc) ? "zero" : "negative")
    end

    if !isempty(zs)
        sort!(zs)
        m,M = extrema(zs)
        d = min((m-a)/2, (b-M)/2)
        if length(zs) > 1
            d′ = minimum(diff(zs))/2
            d = min(d, d′ )
        end
        u = tuple(summarize.(f, zs, d)...)
    else
        u = ()
    end
    !isnothing(azero) && (u = ((zero_oo_NaN = rnd(a), sign_change=ZZ()), u...))
    !isnothing(ainf) && (u = ((zero_oo_NaN = rnd(a), sign_change=ZZ()), u...))
    !isnothing(bzero) && (u = (u...,(zero_oo_NaN = rnd(b), sign_change=ZZ())))
    !isnothing(binf) && (u = (u...,(zero_oo_NaN = rnd(b), sign_change=ZZ())))

    collect(u)
end

abstract type SignChange end
struct PM <: SignChange end
struct MP <: SignChange end
struct PP <: SignChange end
struct MM <: SignChange end
struct ZZ <: SignChange end

function emphasize(io, a, b)
    printstyled(io, string(a); bold=true)
    print(io, " to ")
    printstyled(io, string(b); bold=true)
end
Base.show(io::IO, ::PM) = emphasize(io, +, -)
Base.show(io::IO, ::MP) = emphasize(io, -, +)
Base.show(io::IO, ::PP) = emphasize(io, +, +)
Base.show(io::IO, ::MM) = emphasize(io, -, -)
Base.show(io::IO, ::ZZ) = emphasize(io, "0", "0")


"""
    SignChart(f, a, b; style=:scaled, digits=3, atol=1e-6)

The type returned by [`sign_chart`](@ref) to display a sign chart as a number line. See `sign_chart` for a description of the arguments.
"""
struct SignChart{F,U}
    f::F
    a::Float64
    b::Float64
    u::U      # output of _sign_chart
    style::Symbol
    digits::Int
end

function SignChart(f, a, b; style=:scaled, digits=3, atol=1e-6)
    style in (:linear, :scaled, :tuples) ||
        throw(ArgumentError("style must be :linear, :scaled, or :tuples; got $(repr(style))"))
    SignChart(f, float(a), float(b), _sign_chart(f, a, b; atol), style, digits)
end

# act like the collection of named tuples
_entries(s::SignChart) = s.u isa String ? NamedTuple[] : s.u
Base.length(s::SignChart) = length(_entries(s))
Base.iterate(s::SignChart, st...) = iterate(_entries(s), st...)
Base.eltype(::Type{<:SignChart}) = NamedTuple
Base.getindex(s::SignChart, i) = _entries(s)[i]
Base.firstindex(s::SignChart) = 1
Base.lastindex(s::SignChart) = length(s)
Base.broadcastable(s::SignChart) = _entries(s)

# Round for display. `string` already gives "1.0", not "1." or "1.000".
# Nonzero values are never shown as "0.0"
function _label(x, digits)
    r = round(x; digits)
    iszero(r) && !iszero(x) && (r = round(x; sigdigits=digits))
    string(r + 0.0)   # + 0.0 turns -0.0 into 0.0
end

# use more digits if needed to tell adjacent points apart
function _labels(xs, digits)
    for d in digits:15
        ls = _label.(xs, d)
        allunique(ls) && return ls
    end
    string.(xs)
end

_sign(y) = isnan(y) ? "?" : y > 0 ? "+" : y < 0 ? "-" : "0"

# Sign of f on (u,v): sample several points; "?" if they disagree
function _sign_on(f, u, v)
    ss = unique(_sign(f(u + t * (v - u))) for t in (0.13, 0.37, 0.5, 0.71, 0.89))
    length(ss) == 1 ? only(ss) : "?"
end

# what happens at c, judged relative to sizes of f on either side
function _mark(fc, nbrs)
    isnan(fc) && return "×"
    isinf(fc) && return "∞"
    ys = filter(isfinite, abs.(nbrs))
    isempty(ys) && return "×"
    abs(fc) <= 1e-3 * minimum(ys) && return "0"
    abs(fc) >= 1e3  * maximum(ys) && return "∞"
    "×"
end

# write string s into row, centered on column c
function _put!(row, c, s)
    i = c - length(s) ÷ 2
    row[i:i+length(s)-1] .= collect(s)
end

function Base.show(io::IO, s::SignChart)
    s.style === :tuples && return show(io, MIME("text/plain"), s.u)
    f, a, b = s.f, s.a, s.b
    cs = Float64[uᵢ.zero_oo_NaN for uᵢ in _entries(s)]
    cs = [abs(c) < 1e-10 * (b - a) ? 0.0 : c for c in cs]  # numeric noise

    isend(c) = isapprox(c, a; atol=1e-8) || isapprox(c, b; atol=1e-8)
    xs = vcat(a, filter(!isend, cs), b)
    n = length(xs)

    ys = [f(xs[i]/2 + xs[i+1]/2) for i in 1:n-1]
    signs = [_sign_on(f, xs[i], xs[i+1]) for i in 1:n-1]
    marks = map(1:n) do i
        isend(xs[i]) && !any(c -> isapprox(c, xs[i]; atol=1e-8), cs) && return " "
        fx = f(xs[i])
        m = _mark(fx, ys[max(1, i-1):min(n-1, i)])
        # an endpoint where f is an ordinary number was misidentified
        m == "×" && isfinite(fx) && i in (1, n) ? " " : m
    end
    labels = _labels(xs, s.digits)

    # spacing: even, not to scale. One row of labels if possible, else two
    w = maximum(length, labels)
    margin = w ÷ 2 + 1
    avail = max(displaysize(io)[2], 40) - 2margin - 1
    if s.style === :scaled
        out = _scaled_layout(xs, labels, min(avail, 64), margin)
        # too many points to scale? use even spacing below
        out === nothing || return _draw_scaled(io, out..., labels, signs, marks, margin)
    end
    gap1 = max(8, w + 2)
    gap2 = max(4, w ÷ 2 + 2)
    rows = (n - 1) * gap1 <= avail ? 1 : 2
    gap = rows == 1 ? min(16, avail ÷ (n - 1)) : clamp(avail ÷ (n - 1), gap2, gap1)
    isodd(gap) && gap - 1 >= (rows == 1 ? gap1 : gap2) && (gap -= 1) # center signs

    # still too long? continue on another line, repeating the shared point
    per = max(1, avail ÷ gap)
    for (k, i₀) in enumerate(1:per:n-1)
        i₁ = min(n, i₀ + per)
        k > 1 && print(io, "\n\n")
        _panel(io, i₀:i₁, n, labels, signs, marks, gap, margin, rows)
    end
end

function _panel(io, idx, n, labels, signs, marks, gap, margin, rows)
    col(i) = margin + 1 + (i - first(idx)) * gap
    N = col(last(idx)) + margin
    blank() = fill(' ', N)

    top, line = blank(), blank()
    lbls = [blank() for _ in 1:rows]
    line[col(first(idx)):col(last(idx))] .= '─'
    for i in idx
        line[col(i)] = i == 1 ? '├' : i == n ? '┤' : '┼'
        _put!(top, col(i), marks[i])
        i < last(idx) && _put!(top, col(i) + gap ÷ 2, signs[i])
        r = mod1(i, rows)
        for j in 1:r-1
            lbls[j][col(i)] = '│'
        end
        _put!(lbls[r], col(i), labels[i])
    end
    printstyled(io, rstrip(join(top)); bold=true)
    for r in (line, lbls...)
        print(io, "\n", rstrip(join(r)))
    end
end

# ---- scaled version: up to 4 rows of labels ----

# columns proportional to xs, but at least g apart
function _scaled_cols(xs, W, g)
    n = length(xs)
    c = [round(Int, W * (x - xs[1]) / (xs[end] - xs[1])) for x in xs]
    for i in 2:n;        c[i] = max(c[i], c[i-1] + g); end
    c[n] = W
    for i in n-1:-1:1;   c[i] = min(c[i], c[i+1] - g); end
    c
end

# Assign each label a row in 1:K with no overlaps between labels, or between
# labels and the leader lines to deeper rows. Returns nothing if impossible
function _levels(cols, labels, K)
    n = length(cols)
    span(i) = (l = cols[i] - length(labels[i]) ÷ 2; (l, l + length(labels[i]) - 1))
    function ok(i, ri, j, rj)           # i is left of j
        (_, hi), (lo, _) = span(i), span(j)
        ri == rj ? hi + 1 < lo :        # a space between labels
        ri <  rj ? hi < cols[j] :       # label i misses leader of j
                   lo > cols[i]         # label j misses leader of i
    end
    lev = zeros(Int, n)
    function place(i)
        i > n && return true
        for r in 1:K
            if all(j -> ok(j, lev[j], i, r), 1:i-1)
                lev[i] = r
                place(i + 1) && return true
            end
        end
        false
    end
    place(1) ? lev : nothing
end

function _scaled_layout(xs, labels, W, margin; K=4)
    for g in 4:W÷(length(xs) - 1)       # smallest distortion that fits
        cols = _scaled_cols(xs, W, g) .+ (margin + 1)
        for k in 1:K
            lev = _levels(cols, labels, k)
            lev === nothing || return (cols, lev)
        end
    end
    nothing
end

function _draw_scaled(io, cols, lev, labels, signs, marks, margin)
    n = length(cols)
    blank() = fill(' ', cols[end] + margin)
    top, line = blank(), blank()
    lbls = [blank() for _ in 1:maximum(lev)]
    line[cols[1]:cols[end]] .= '─'
    for i in 1:n
        line[cols[i]] = i == 1 ? '├' : i == n ? '┤' : '┼'
        _put!(top, cols[i], marks[i])
        i < n && _put!(top, (cols[i] + cols[i+1]) ÷ 2, signs[i])
        for j in 1:lev[i]-1
            lbls[j][cols[i]] = '│'
        end
        _put!(lbls[lev[i]], cols[i], labels[i])
    end
    printstyled(io, rstrip(join(top)); bold=true)
    for r in (line, lbls...)
        print(io, "\n", rstrip(join(r)))
    end
end
