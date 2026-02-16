"""
    OutlierParameters

Configuration for the outlier-aware recourse reformulation.

Fields:
- `quantile_low`: lower quantile level (e.g., 0.25 for VaR25).
- `quantile_high`: upper quantile level (e.g., 0.75 for VaR75).
- `outlier_multiplier`: multiplier in `tau = outlier_multiplier * (z_high - z_low)`.
- `penalty_M`: recourse value assigned when a scenario is marked as outlier.
- `big_m_Q`: big-M used in quantile and logical linearization con straints.
- `epsilon`: strictness margin in the equivalence `o = 1 <=> Q >= tau`.
"""
Base.@kwdef struct OutlierParameters
    quantile_low::Float64 = 0.25
    quantile_high::Float64 = 0.75
    outlier_multiplier::Float64 = 3.0
    penalty_M::Float64 = 1.0e4
    big_m_Q::Float64 = 1.0e5
    epsilon::Float64 = 1.0e-6
end

"""
    SolverParameters

Optional knobs for the MIP solver interface.

Fields:
- `silent`: suppress solver logs.
- `time_limit_sec`: wall-clock time limit in seconds (`nothing` means no limit).
- `relative_mip_gap`: target relative MIP gap (`nothing` means solver default).
"""
Base.@kwdef struct SolverParameters
    silent::Bool = true
    time_limit_sec::Union{Nothing,Float64} = nothing
    relative_mip_gap::Union{Nothing,Float64} = nothing
end

"""
    quantile_indices(params, n_scenarios)

Return `(k_low, k_high)` where `k_low = ceil(quantile_low * n_scenarios)` and
`k_high = ceil(quantile_high * n_scenarios)`.
"""
function quantile_indices(params::OutlierParameters, n_scenarios::Integer)
    n_scenarios > 0 || throw(ArgumentError("n_scenarios must be positive."))
    k_low = ceil(Int, params.quantile_low * n_scenarios)
    k_high = ceil(Int, params.quantile_high * n_scenarios)
    return k_low, k_high
end
