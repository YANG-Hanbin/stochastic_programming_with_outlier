function _default_optimizer()
    try
        @eval import Gurobi
        return Gurobi.Optimizer
    catch err
        throw(ArgumentError(
            "Default solver is Gurobi, but Gurobi.jl is not available in the active environment. " *
            "Install and configure Gurobi, or pass an explicit optimizer (e.g., HiGHS.Optimizer). " *
            "Original error: $(sprint(showerror, err))",
        ))
    end
end

function _has_primal_solution(model::JuMP.Model)
    if JuMP.result_count(model) == 0
        return false
    end

    status = JuMP.primal_status(model)
    return status == MOI.FEASIBLE_POINT || status == MOI.NEARLY_FEASIBLE_POINT
end

"""
    solve_instance(instance; optimizer=_default_optimizer(), solver_params=SolverParameters())

Build and solve the deterministic-equivalent model, then return structured outputs.
"""
function solve_instance(
    instance::SPWOInstance;
    optimizer = _default_optimizer(),
    solver_params::SolverParameters = SolverParameters(),
)
    artifacts = build_model(instance; optimizer = optimizer, solver_params = solver_params)
    model = artifacts.model

    JuMP.optimize!(model)

    termination = JuMP.termination_status(model)
    primal = JuMP.primal_status(model)

    if !_has_primal_solution(model)
        return SPWOSolution(
            termination,
            primal,
            nothing,
            Float64[],
            Vector{Vector{Float64}}(),
            Float64[],
            Float64[],
            nothing,
            nothing,
            nothing,
            Bool[],
            model,
        )
    end

    x_val = Float64.(JuMP.value.(artifacts.x))
    y_val = [Float64.(JuMP.value.(y_ω)) for y_ω in artifacts.y]
    Q_val = Float64.(JuMP.value.(artifacts.Q))
    q_val = Float64.(JuMP.value.(artifacts.q))
    z_low_val = Float64(JuMP.value(artifacts.z_low))
    z_high_val = Float64(JuMP.value(artifacts.z_high))
    tau_val = Float64(JuMP.value(artifacts.tau))
    outlier_val = [JuMP.value(v) >= 0.5 for v in artifacts.outlier_flag]

    return SPWOSolution(
        termination,
        primal,
        Float64(JuMP.objective_value(model)),
        x_val,
        y_val,
        Q_val,
        q_val,
        z_low_val,
        z_high_val,
        tau_val,
        outlier_val,
        model,
    )
end
