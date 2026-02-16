module StochasticProgrammingWithOutlier

using JuMP
import MathOptInterface as MOI
using LinearAlgebra
using Random

include("parameters.jl")
include("types.jl")
include("validation.jl")
include("model.jl")
include("solve.jl")
include("sslp.jl")

export ConstraintSense, LE, GE, EQ
export FirstStageData, ScenarioData, SPWOInstance
export OutlierParameters, SolverParameters, quantile_indices
export SPWOModelArtifacts, SPWOSolution
export validate_instance, build_model, solve_instance
export build_sslp_instance, generate_random_sslp_data

end # module StochasticProgrammingWithOutlier
