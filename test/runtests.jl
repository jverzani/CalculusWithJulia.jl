using CalculusWithJulia
using Test


## test package
@testset "test packages" begin

    ## Roots
    @test fzero(sin, 3, 4)  ≈ pi
    @test fzero(sin, 3.0)  ≈ pi

    ## ForwardDiff
    f(x) = sin(x)
    @test f'(2)  ≈ cos(2)
    @test f''(2)  ≈ -sin(2)


end

@testset "test functions" begin

    f(x) = sin(x)
    c = pi/4
    fn = tangent(f, c)
    @test fn(1)  ≈ f(c) + f'(c)*(1 - c)

    fn = secant(f, pi/6, pi/3)
    @test fn(pi/4) <= f(pi/4)

    out = lim(x -> sin(x)/x, 0)
    @test_broken out[end, 2]  ≈ 1 # an iterator now


    out = sign_chart(x -> (x-1)*(x-2)/(x-3), 0, 4)
    @test all([o[1] for o ∈ out] .≈[1,2,3])

    # isolated points where f is undefined
    pts(f, a, b) = [o[1] for o ∈ sign_chart(f, a, b)]
    for (a, b) ∈ ((-3, 3), (-2, 3), (0, 3))
        @test any(x -> abs(x) < 1e-6, pts(x -> sin(x)/x, a, b))
    end
    @test pts(x -> sin(x - pi)/(x - pi), 0, 5) ≈ [pi]
    @test pts(x -> (x^2 - 1)/(x - 1), -3, 4) ≈ [-1, 1]
    out = sign_chart(x -> abs(x)/x, -1, 1)
    @test length(out) == 1 && out[1].sign_change isa CalculusWithJulia.MP
    @test sign_chart(x -> x^2 + 1, -3, 3; style=:tuples) == "No sign change, always positive"
    @test sign_chart(x -> -x^2 - 1, -3, 3; style=:tuples) == "No sign change, always negative"
end

@testset "SignChart display" begin
    rows(args...; kwargs...) = split(sprint(show, sign_chart(args...; kwargs...)), "\n")
    f(x) = (x-1)*(x-2)/(x-3)
    for style ∈ (:linear, :scaled)
        signs, line, labels = rows(f, 0, 4; style)
        @test split(signs) == ["-", "0", "+", "0", "-", "∞", "+"]
        @test split(labels) == ["0.0", "1.0", "2.0", "3.0", "4.0"]
    end
    @test rows(x -> x*(x-1)*(x-8), -2, 10) == rows(x -> x*(x-1)*(x-8), -2, 10; style=:scaled)
    @test_throws ArgumentError sign_chart(f, 0, 4; style=:other)

    # all styles act like the collection of named tuples
    tups = sign_chart(f, 0, 4; style=:tuples)
    @test tups isa Vector
    for style ∈ (:linear, :scaled)
        out = sign_chart(f, 0, 4; style)
        @test collect(out) == tups
        @test out[1] == tups[1] && out[end] == tups[end]
        @test first.(out) == first.(tups)
    end
    @test isempty(sign_chart(x -> x^2 + 1, -3, 3))

    @test split(rows(x -> sin(x)/x, -3, 3)[1]) == ["+", "×", "+"]
    @test split(rows(tan, 0, 3)[1]) == ["0", "+", "∞", "-"]
    @test split(rows(x -> x^2 + 1, -3, 3)[1]) == ["+"]

    # distinct values get distinct labels, rounded values keep one decimal
    r = join(rows(x -> (x-1)*(x-1.0001)*(x-2), 0, 3), " ")
    @test occursin(" 1.0 ", r) && occursin("1.0001", r)

    # stays within the display, even with many points
    out = sprint(show, sign_chart(sin, 0, 100); context=:displaysize=>(24, 80))
    @test all(<=(80) ∘ length, split(out, "\n"))

    @test riemann(sin, 0, pi, 10_000)  ≈ 2
end


@testset "2d" begin

    x = [[1,2,3], [4,5,6]]
    @test unzip(x)[1] == [1, 4]
    @test unzip(x)[2] == [2, 5]
    @test unzip(x)[3] == [3, 6]

    @test length(unzip(x -> x, 0, 1)[1])  <= 50 # 21
    @test length(unzip(x-> sin(10pi*x), 0, 1)[1]) >= 50 # 233

    @test uvec([2,2]) == 1/sqrt(2) * [1,1]

end
