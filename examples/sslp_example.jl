import Pkg

# Ensure the local project environment is active even when launched via
# VS Code Code Runner (`julia /abs/path/to/file.jl`).
const PROJECT_ROOT = normpath(joinpath(@__DIR__, ".."))
Pkg.activate(PROJECT_ROOT; io = devnull)
Pkg.instantiate(; io = devnull)

using StochasticProgrammingWithOutlier
using Gurobi

# 1) Generate reproducible SSLP data.
data = generate_random_sslp_data(
    seed = 2026,
    n_facilities = 4,
    n_customers = 5,
    n_scenarios = 100,
    demand_mean = 20.0,
    demand_std = 50.0,
)

# 2) Build outlier-aware instance.
instance = build_sslp_instance(
    opening_cost = data.opening_cost,
    capacities = data.capacities,
    shipping_cost = data.shipping_cost,
    shortage_cost = data.shortage_cost,
    demand_scenarios = data.demand_scenarios,
    # Enable MIP recourse for SSLP by making second-stage variables integer.
    shipment_var_type = :integer,
    shortage_var_type = :integer,
    outlier = OutlierParameters(
        quantile_low = 0.25,
        quantile_high = 0.75,
        outlier_multiplier = 3.0,
        penalty_M = 5000.0,
        big_m_Q = 2.0e4,
        epsilon = 1.0e-6,
    ),
)

# 3) Solve the MILP.
solution = solve_instance(
    instance;
    optimizer = Gurobi.Optimizer,
    solver_params = SolverParameters(silent = false, relative_mip_gap = 1.0e-4),
)

println("Termination status: ", solution.termination_status)
println("Primal status:      ", solution.primal_status)
println("Objective value:    ", solution.objective_value)
println("Open facilities x:  ", solution.x)
println("z_low, z_high:      ", solution.z_low, ", ", solution.z_high)
println("tau:                ", solution.tau)
println("Outlier count:      ", count(solution.outlier_flag), " / ", length(solution.outlier_flag))
