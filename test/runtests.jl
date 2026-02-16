using Test
using StochasticProgrammingWithOutlier
using HiGHS
using JuMP
import MathOptInterface as MOI

function build_reference_instance()
    first = FirstStageData([0.0]; lb = [0.0], ub = [0.0])

    demands = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 40.0]
    scenarios = ScenarioData[]
    for d in demands
        # y is forced to equal demand d by combining:
        # y >= d  and  -y >= -d  (i.e., y <= d).
        T = zeros(2, 1)
        B = reshape([1.0, -1.0], 2, 1)
        h = [d, -d]
        c = [1.0]
        push!(scenarios, ScenarioData(T, B, h, c))
    end

    outlier = OutlierParameters(
        penalty_M = 100.0,
        big_m_Q = 200.0,
        epsilon = 1.0e-6,
    )

    return SPWOInstance(first, scenarios; outlier = outlier), demands
end

@testset "Quantile Index Utility" begin
    params = OutlierParameters(quantile_low = 0.25, quantile_high = 0.75)
    k_low, k_high = quantile_indices(params, 8)
    @test k_low == 2
    @test k_high == 6
end

@testset "Validation" begin
    first = FirstStageData([1.0]; lb = [0.0], ub = [1.0])
    bad_scenario = ScenarioData(zeros(1, 2), ones(1, 1), [1.0], [1.0])
    instance = SPWOInstance(first, [bad_scenario])

    @test_throws ArgumentError validate_instance(instance)
end

@testset "Deterministic Equivalent Solve" begin
    instance, demands = build_reference_instance()

    sol = solve_instance(
        instance;
        optimizer = HiGHS.Optimizer,
        solver_params = SolverParameters(silent = true),
    )

    @test sol.termination_status == MOI.OPTIMAL
    @test sol.primal_status == MOI.FEASIBLE_POINT

    @test sol.objective_value !== nothing
    @test isapprox(sol.objective_value, 16.0; atol = 1e-6)

    @test isapprox(sol.z_low, 2.0; atol = 1e-6)
    @test isapprox(sol.z_high, 6.0; atol = 1e-6)
    @test isapprox(sol.tau, 12.0; atol = 1e-6)

    @test length(sol.Q) == length(demands)
    @test all(isapprox(sol.Q[i], demands[i]; atol = 1e-6) for i in eachindex(demands))

    @test count(sol.outlier_flag) == 1
    @test sol.outlier_flag[end]

    @test all(isapprox(sol.q[i], demands[i]; atol = 1e-6) for i in 1:length(demands)-1)
    @test isapprox(sol.q[end], 100.0; atol = 1e-6)
end

@testset "SSLP Builder Integration" begin
    data = generate_random_sslp_data(
        seed = 7,
        n_facilities = 3,
        n_customers = 4,
        n_scenarios = 10,
    )

    instance = build_sslp_instance(
        opening_cost = data.opening_cost,
        capacities = data.capacities,
        shipping_cost = data.shipping_cost,
        shortage_cost = data.shortage_cost,
        demand_scenarios = data.demand_scenarios,
        outlier = OutlierParameters(
            penalty_M = 200.0,
            big_m_Q = 1.0e4,
            epsilon = 1.0e-6,
        ),
    )

    sol = solve_instance(
        instance;
        optimizer = HiGHS.Optimizer,
        solver_params = SolverParameters(silent = true),
    )

    @test sol.termination_status == MOI.OPTIMAL
    @test length(sol.x) == 3
    @test length(sol.Q) == 10
    @test length(sol.q) == 10
    @test length(sol.outlier_flag) == 10
end

@testset "Second-Stage Integer/Binary Domain Support" begin
    first = FirstStageData([0.0]; lb = [0.0], ub = [0.0])

    # Recourse has 2 variables:
    # y1 is integer in [0, 10], y2 is binary in [0, 1].
    scenario = ScenarioData(
        zeros(1, 1),
        [1.0 1.0],
        [0.0],
        [1.0, 1.0];
        lb = [0.0, 0.0],
        ub = [10.0, 1.0],
        integer_indices = [1],
        binary_indices = [2],
    )

    instance = SPWOInstance(first, [scenario])
    artifacts = build_model(instance; optimizer = HiGHS.Optimizer, solver_params = SolverParameters(silent = true))

    @test JuMP.is_integer(artifacts.y[1][1])
    @test JuMP.is_binary(artifacts.y[1][2])
end

@testset "SSLP Integer Recourse Variant" begin
    data = generate_random_sslp_data(
        seed = 11,
        n_facilities = 2,
        n_customers = 3,
        n_scenarios = 4,
    )

    instance = build_sslp_instance(
        opening_cost = data.opening_cost,
        capacities = data.capacities,
        shipping_cost = data.shipping_cost,
        shortage_cost = data.shortage_cost,
        demand_scenarios = data.demand_scenarios,
        shipment_var_type = :integer,
        shortage_var_type = :integer,
        outlier = OutlierParameters(
            penalty_M = 150.0,
            big_m_Q = 1.0e4,
            epsilon = 1.0e-6,
        ),
    )

    @test !isempty(instance.scenarios[1].integer_indices)
    @test isempty(instance.scenarios[1].binary_indices)

    artifacts = build_model(instance; optimizer = HiGHS.Optimizer, solver_params = SolverParameters(silent = true))
    @test JuMP.is_integer(artifacts.y[1][1])
end
