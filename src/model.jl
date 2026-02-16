function _apply_solver_parameters!(model::JuMP.Model, solver_params::SolverParameters)
    solver_params.silent && JuMP.set_silent(model)

    if !isnothing(solver_params.time_limit_sec)
        JuMP.set_time_limit_sec(model, solver_params.time_limit_sec)
    end

    if !isnothing(solver_params.relative_mip_gap)
        JuMP.set_attribute(model, MOI.RelativeGapTolerance(), solver_params.relative_mip_gap)
    end

    return model
end

"""
    build_model(instance; optimizer, solver_params=SolverParameters())

Create the deterministic-equivalent MILP of the outlier-aware two-stage model.
"""
function build_model(
    instance::SPWOInstance;
    optimizer,
    solver_params::SolverParameters = SolverParameters(),
)
    validate_instance(instance)

    first = instance.first_stage
    scenarios = instance.scenarios
    params = instance.outlier

    n_x = length(first.cost)
    n_scenarios = length(scenarios)

    model = JuMP.Model(optimizer)
    _apply_solver_parameters!(model, solver_params)

    # First-stage decision vector x with user-provided bounds/domains.
    @variable(model, first.lb[i] <= x[i = 1:n_x] <= first.ub[i])

    for i in first.binary_indices
        JuMP.set_binary(x[i])
    end
    for i in first.integer_indices
        JuMP.set_integer(x[i])
    end

    for r in 1:size(first.A, 1)
        lhs = sum(first.A[r, j] * x[j] for j in 1:n_x)
        sense = first.senses[r]

        if sense == LE
            @constraint(model, lhs <= first.b[r])
        elseif sense == GE
            @constraint(model, lhs >= first.b[r])
        else
            @constraint(model, lhs == first.b[r])
        end
    end

    # Scenario-specific recourse variables y_ω.
    y = Vector{Vector{JuMP.VariableRef}}(undef, n_scenarios)
    @variable(model, Q[1:n_scenarios])

    for ω in 1:n_scenarios
        s = scenarios[ω]
        n_y = size(s.B, 2)

        # Use anonymous container syntax to avoid symbol re-registration
        # across scenarios while still keeping readable base names.
        y_ω = @variable(
            model,
            [i = 1:n_y],
            lower_bound = s.lb[i],
            upper_bound = s.ub[i],
            base_name = "y_$(ω)",
        )

        for i in s.binary_indices
            JuMP.set_binary(y_ω[i])
        end
        for i in s.integer_indices
            JuMP.set_integer(y_ω[i])
        end

        y[ω] = y_ω

        for r in 1:size(s.T, 1)
            @constraint(
                model,
                sum(s.T[r, j] * x[j] for j in 1:n_x) +
                sum(s.B[r, j] * y_ω[j] for j in 1:n_y) >= s.h[r],
            )
        end

        @constraint(model, Q[ω] == sum(s.c[j] * y_ω[j] for j in 1:n_y))
    end

    # Quantile variables and outlier logic binaries.
    @variable(model, z_low)
    @variable(model, z_high)
    @variable(model, tau)
    @variable(model, q[1:n_scenarios])

    @variable(model, outlier_flag[1:n_scenarios], Bin)
    @variable(model, a_low[1:n_scenarios], Bin)
    @variable(model, a_high[1:n_scenarios], Bin)
    @variable(model, b_low[1:n_scenarios], Bin)
    @variable(model, b_high[1:n_scenarios], Bin)

    k_low, k_high = quantile_indices(params, n_scenarios)
    U = params.big_m_Q
    M = params.penalty_M

    # (B) Decision-dependent lower quantile z_low.
    for ω in 1:n_scenarios
        @constraint(model, Q[ω] <= z_low + U * (1 - a_low[ω]))
        @constraint(model, Q[ω] >= z_low - U * (1 - b_low[ω]))
    end
    @constraint(model, sum(a_low) >= k_low)
    @constraint(model, sum(b_low) >= n_scenarios - k_low + 1)

    # (C) Decision-dependent upper quantile z_high.
    for ω in 1:n_scenarios
        @constraint(model, Q[ω] <= z_high + U * (1 - a_high[ω]))
        @constraint(model, Q[ω] >= z_high - U * (1 - b_high[ω]))
    end
    @constraint(model, sum(a_high) >= k_high)
    @constraint(model, sum(b_high) >= n_scenarios - k_high + 1)

    # (D) Outlier rule: outlier_flag[ω] = 1  <=>  Q[ω] >= tau.
    @constraint(model, tau == params.outlier_multiplier * (z_high - z_low))
    for ω in 1:n_scenarios
        @constraint(model, Q[ω] - tau >= -U * (1 - outlier_flag[ω]))
        @constraint(model, Q[ω] - tau <= U * outlier_flag[ω] - params.epsilon)
    end

    # (E) Enforce q[ω] = M for outliers, else q[ω] = Q[ω].
    for ω in 1:n_scenarios
        @constraint(model, q[ω] <= Q[ω] + U * outlier_flag[ω])
        @constraint(model, q[ω] >= Q[ω] - U * outlier_flag[ω])
        @constraint(model, q[ω] <= M + U * (1 - outlier_flag[ω]))
        @constraint(model, q[ω] >= M - U * (1 - outlier_flag[ω]))
    end

    @objective(
        model,
        Min,
        sum(first.cost[j] * x[j] for j in 1:n_x) + (1.0 / n_scenarios) * sum(q),
    )

    return SPWOModelArtifacts(model, collect(x), y, collect(Q), collect(q), z_low, z_high, tau, collect(outlier_flag))
end
