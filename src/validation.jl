"""
    validate_instance(instance)

Strictly validate dimensions, index sets, and parameter ranges before model creation.
Throws `ArgumentError` with a combined message when any issue is detected.
"""
function validate_instance(instance::SPWOInstance)
    errors = String[]

    first = instance.first_stage
    scenarios = instance.scenarios
    params = instance.outlier

    n_x = length(first.cost)
    n_x > 0 || push!(errors, "First-stage variable vector x must have positive dimension.")

    length(first.lb) == n_x || push!(errors, "length(lb) must equal length(cost).")
    length(first.ub) == n_x || push!(errors, "length(ub) must equal length(cost).")

    if length(first.lb) == n_x && length(first.ub) == n_x
        for i in eachindex(first.lb)
            first.lb[i] <= first.ub[i] || push!(errors, "Invalid bounds at x[$i]: lb > ub.")
        end
    end

    size(first.A, 2) == n_x || push!(errors, "First-stage matrix A must have n_x columns.")
    size(first.A, 1) == length(first.b) || push!(errors, "First-stage A row count must match length(b).")
    size(first.A, 1) == length(first.senses) || push!(errors, "First-stage A row count must match length(senses).")

    binary_set = Set(first.binary_indices)
    integer_set = Set(first.integer_indices)

    for i in first.binary_indices
        1 <= i <= n_x || push!(errors, "binary_indices contains out-of-range index $i.")
    end
    for i in first.integer_indices
        1 <= i <= n_x || push!(errors, "integer_indices contains out-of-range index $i.")
    end

    isempty(intersect(binary_set, integer_set)) ||
        push!(errors, "binary_indices and integer_indices must be disjoint.")

    isempty(scenarios) && push!(errors, "At least one scenario is required.")

    for (ω, s) in pairs(scenarios)
        size(s.T, 2) == n_x || push!(errors, "Scenario $ω: T has wrong number of x-columns.")

        m = size(s.T, 1)
        size(s.B, 1) == m || push!(errors, "Scenario $ω: B row count must match T row count.")
        length(s.h) == m || push!(errors, "Scenario $ω: h length must match T row count.")

        n_y = size(s.B, 2)
        n_y > 0 || push!(errors, "Scenario $ω: recourse dimension n_y must be positive.")
        length(s.c) == n_y || push!(errors, "Scenario $ω: c length must match B column count.")
        length(s.lb) == n_y || push!(errors, "Scenario $ω: length(lb) must match B column count.")
        length(s.ub) == n_y || push!(errors, "Scenario $ω: length(ub) must match B column count.")

        if length(s.lb) == n_y && length(s.ub) == n_y
            for i in 1:n_y
                s.lb[i] <= s.ub[i] || push!(errors, "Scenario $ω: invalid bounds at y[$i]: lb > ub.")
            end
        end

        bin_set = Set(s.binary_indices)
        int_set = Set(s.integer_indices)
        isempty(intersect(bin_set, int_set)) ||
            push!(errors, "Scenario $ω: binary_indices and integer_indices must be disjoint.")

        for i in s.binary_indices
            1 <= i <= n_y || push!(errors, "Scenario $ω: binary_indices contains out-of-range index $i.")
        end
        for i in s.integer_indices
            1 <= i <= n_y || push!(errors, "Scenario $ω: integer_indices contains out-of-range index $i.")
        end
    end

    0.0 < params.quantile_low < 1.0 ||
        push!(errors, "quantile_low must lie in (0, 1).")
    0.0 < params.quantile_high < 1.0 ||
        push!(errors, "quantile_high must lie in (0, 1).")
    params.quantile_low < params.quantile_high ||
        push!(errors, "quantile_low must be strictly smaller than quantile_high.")

    params.outlier_multiplier > 0.0 || push!(errors, "outlier_multiplier must be positive.")
    params.penalty_M >= 0.0 || push!(errors, "penalty_M must be nonnegative.")
    params.big_m_Q > 0.0 || push!(errors, "big_m_Q must be positive.")
    params.epsilon > 0.0 || push!(errors, "epsilon must be positive.")

    if !isempty(scenarios)
        k_low, k_high = quantile_indices(params, length(scenarios))
        1 <= k_low <= length(scenarios) || push!(errors, "k_low is out of range after quantile index computation.")
        1 <= k_high <= length(scenarios) || push!(errors, "k_high is out of range after quantile index computation.")
    end

    isempty(errors) || throw(ArgumentError(join(errors, "\n")))
    return nothing
end
