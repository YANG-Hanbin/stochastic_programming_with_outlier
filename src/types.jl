@enum ConstraintSense LE GE EQ

"""
    FirstStageData

Container for first-stage decision definition:
- linear objective `cost'x`
- bound/domain information for `x`
- optional linear constraints over `x`
"""
struct FirstStageData
    cost::Vector{Float64}
    lb::Vector{Float64}
    ub::Vector{Float64}
    binary_indices::Vector{Int}
    integer_indices::Vector{Int}
    A::Matrix{Float64}
    b::Vector{Float64}
    senses::Vector{ConstraintSense}
end

function FirstStageData(
    cost::AbstractVector{<:Real};
    lb::AbstractVector{<:Real} = zeros(length(cost)),
    ub::AbstractVector{<:Real} = fill(Inf, length(cost)),
    binary_indices::AbstractVector{<:Integer} = Int[],
    integer_indices::AbstractVector{<:Integer} = Int[],
    A::AbstractMatrix{<:Real} = zeros(0, length(cost)),
    b::AbstractVector{<:Real} = zeros(0),
    senses::AbstractVector{ConstraintSense} = fill(GE, size(A, 1)),
)
    return FirstStageData(
        Float64.(collect(cost)),
        Float64.(collect(lb)),
        Float64.(collect(ub)),
        Int.(collect(binary_indices)),
        Int.(collect(integer_indices)),
        Float64.(Array(A)),
        Float64.(collect(b)),
        collect(senses),
    )
end

"""
    ScenarioData

Single scenario block `(T_ω, B_ω, h_ω, c_ω)` used in

`Q_ω = min { c_ω' y_ω : T_ω x + B_ω y_ω >= h_ω, y_ω ∈ Y_ω }`.

`Y_ω` supports continuous/integer/binary recourse variables through:
- `lb`, `ub`: variable bounds
- `binary_indices`: positions constrained to binary
- `integer_indices`: positions constrained to integer
"""
struct ScenarioData
    T::Matrix{Float64}
    B::Matrix{Float64}
    h::Vector{Float64}
    c::Vector{Float64}
    lb::Vector{Float64}
    ub::Vector{Float64}
    binary_indices::Vector{Int}
    integer_indices::Vector{Int}
end

function ScenarioData(
    T::AbstractMatrix{<:Real},
    B::AbstractMatrix{<:Real},
    h::AbstractVector{<:Real},
    c::AbstractVector{<:Real},
    ;
    lb::AbstractVector{<:Real} = zeros(size(B, 2)),
    ub::AbstractVector{<:Real} = fill(Inf, size(B, 2)),
    binary_indices::AbstractVector{<:Integer} = Int[],
    integer_indices::AbstractVector{<:Integer} = Int[],
)
    return ScenarioData(
        Float64.(Array(T)),
        Float64.(Array(B)),
        Float64.(collect(h)),
        Float64.(collect(c)),
        Float64.(collect(lb)),
        Float64.(collect(ub)),
        Int.(collect(binary_indices)),
        Int.(collect(integer_indices)),
    )
end

"""
    SPWOInstance

Full deterministic-equivalent input instance.
"""
struct SPWOInstance
    first_stage::FirstStageData
    scenarios::Vector{ScenarioData}
    outlier::OutlierParameters
end

function SPWOInstance(
    first_stage::FirstStageData,
    scenarios::AbstractVector{ScenarioData};
    outlier::OutlierParameters = OutlierParameters(),
)
    return SPWOInstance(first_stage, collect(scenarios), outlier)
end

"""
    SPWOModelArtifacts

Internal references returned by model builder to enable robust extraction after solve.
"""
struct SPWOModelArtifacts
    model::JuMP.Model
    x::Vector{JuMP.VariableRef}
    y::Vector{Vector{JuMP.VariableRef}}
    Q::Vector{JuMP.VariableRef}
    q::Vector{JuMP.VariableRef}
    z_low::JuMP.VariableRef
    z_high::JuMP.VariableRef
    tau::JuMP.VariableRef
    outlier_flag::Vector{JuMP.VariableRef}
end

"""
    SPWOSolution

Structured solve output.
"""
struct SPWOSolution
    termination_status::MOI.TerminationStatusCode
    primal_status::MOI.ResultStatusCode
    objective_value::Union{Nothing,Float64}
    x::Vector{Float64}
    y::Vector{Vector{Float64}}
    Q::Vector{Float64}
    q::Vector{Float64}
    z_low::Union{Nothing,Float64}
    z_high::Union{Nothing,Float64}
    tau::Union{Nothing,Float64}
    outlier_flag::Vector{Bool}
    model::JuMP.Model
end
