"""
    build_sslp_instance(; ...)

Build an outlier-aware two-stage instance from canonical SSLP data.

SSLP mapping used here:
- First stage: binary facility opening variables `x_i`.
- Second stage per scenario:
  - shipment variables `ship[i, j, ω] >= 0`
  - shortage variables `short[j, ω] >= 0`
  - capacity constraints: `sum_j ship[i, j, ω] <= capacity_i * x_i`
  - demand constraints: `sum_i ship[i, j, ω] + short[j, ω] >= demand[j, ω]`

Recourse variable type can be configured by:
- `shipment_var_type`: `:continuous`, `:integer`, or `:binary`
- `shortage_var_type`: `:continuous`, `:integer`, or `:binary`
"""
function _validate_var_type(var_type::Symbol, var_name::String)
    var_type in (:continuous, :integer, :binary) || throw(ArgumentError(
        "$var_name must be one of :continuous, :integer, :binary.",
    ))
end

function build_sslp_instance(
    ;
    opening_cost::AbstractVector{<:Real},
    capacities::AbstractVector{<:Real},
    shipping_cost::AbstractMatrix{<:Real},
    shortage_cost::AbstractVector{<:Real},
    demand_scenarios::AbstractMatrix{<:Real},
    outlier::OutlierParameters = OutlierParameters(),
    binary_opening::Bool = true,
    shipment_var_type::Symbol = :continuous,
    shortage_var_type::Symbol = :continuous,
)
    _validate_var_type(shipment_var_type, "shipment_var_type")
    _validate_var_type(shortage_var_type, "shortage_var_type")

    opening_cost_f = Float64.(collect(opening_cost))
    capacities_f = Float64.(collect(capacities))
    shipping_cost_f = Float64.(Array(shipping_cost))
    shortage_cost_f = Float64.(collect(shortage_cost))
    demand_f = Float64.(Array(demand_scenarios))

    n_facilities = length(opening_cost_f)
    n_customers = length(shortage_cost_f)
    n_scenarios = size(demand_f, 2)

    length(capacities_f) == n_facilities ||
        throw(ArgumentError("capacities length must equal opening_cost length."))

    size(shipping_cost_f, 1) == n_facilities ||
        throw(ArgumentError("shipping_cost row count must equal number of facilities."))

    size(shipping_cost_f, 2) == n_customers ||
        throw(ArgumentError("shipping_cost column count must equal number of customers."))

    size(demand_f, 1) == n_customers ||
        throw(ArgumentError("demand_scenarios row count must equal number of customers."))

    n_scenarios > 0 || throw(ArgumentError("At least one demand scenario is required."))

    lb = zeros(n_facilities)
    ub = binary_opening ? ones(n_facilities) : fill(Inf, n_facilities)
    binary_indices = binary_opening ? collect(1:n_facilities) : Int[]

    first_stage = FirstStageData(
        opening_cost_f;
        lb = lb,
        ub = ub,
        binary_indices = binary_indices,
    )

    n_ship = n_facilities * n_customers
    n_short = n_customers
    n_y = n_ship + n_short
    ship_range = 1:n_ship
    short_range = (n_ship + 1):n_y

    recourse_lb = zeros(n_y)
    recourse_ub = fill(Inf, n_y)
    recourse_binary_indices = Int[]
    recourse_integer_indices = Int[]

    if shipment_var_type == :binary
        recourse_ub[ship_range] .= 1.0
        append!(recourse_binary_indices, collect(ship_range))
    elseif shipment_var_type == :integer
        append!(recourse_integer_indices, collect(ship_range))
    end

    if shortage_var_type == :binary
        recourse_ub[short_range] .= 1.0
        append!(recourse_binary_indices, collect(short_range))
    elseif shortage_var_type == :integer
        append!(recourse_integer_indices, collect(short_range))
    end

    c = zeros(n_y)
    for i in 1:n_facilities
        for j in 1:n_customers
            idx = (i - 1) * n_customers + j
            c[idx] = shipping_cost_f[i, j]
        end
    end
    for j in 1:n_customers
        c[n_ship + j] = shortage_cost_f[j]
    end

    scenarios = Vector{ScenarioData}(undef, n_scenarios)
    for ω in 1:n_scenarios
        m = n_facilities + n_customers
        T = zeros(m, n_facilities)
        B = zeros(m, n_y)
        h = zeros(m)

        # Facility-capacity rows.
        for i in 1:n_facilities
            T[i, i] = capacities_f[i]
            for j in 1:n_customers
                idx = (i - 1) * n_customers + j
                B[i, idx] = -1.0
            end
        end

        # Customer-demand rows.
        for j in 1:n_customers
            row = n_facilities + j
            for i in 1:n_facilities
                idx = (i - 1) * n_customers + j
                B[row, idx] = 1.0
            end
            B[row, n_ship + j] = 1.0
            h[row] = demand_f[j, ω]
        end

        scenarios[ω] = ScenarioData(
            T,
            B,
            h,
            c;
            lb = recourse_lb,
            ub = recourse_ub,
            binary_indices = recourse_binary_indices,
            integer_indices = recourse_integer_indices,
        )
    end

    return SPWOInstance(first_stage, scenarios; outlier = outlier)
end

"""
    generate_random_sslp_data(; seed=42, ...)

Create reproducible random SSLP data for experiments and tests.
Returns a named tuple directly consumable by `build_sslp_instance`.
"""
function generate_random_sslp_data(
    ;
    seed::Integer = 42,
    n_facilities::Integer = 3,
    n_customers::Integer = 4,
    n_scenarios::Integer = 12,
    demand_mean::Float64 = 30.0,
    demand_std::Float64 = 7.0,
)
    n_facilities > 0 || throw(ArgumentError("n_facilities must be positive."))
    n_customers > 0 || throw(ArgumentError("n_customers must be positive."))
    n_scenarios > 0 || throw(ArgumentError("n_scenarios must be positive."))
    demand_std > 0.0 || throw(ArgumentError("demand_std must be positive."))

    rng = MersenneTwister(seed)

    opening_cost = Float64.(rand(rng, 35:65, n_facilities))
    capacities = Float64.(rand(rng, 45:80, n_facilities))
    shipping_cost = 2.0 .+ 6.0 .* rand(rng, n_facilities, n_customers)
    shortage_cost = 20.0 .+ 8.0 .* rand(rng, n_customers)

    # Demand generation:
    # 1) sample ε ~ N(0, 1)
    # 2) set raw_demand = demand_mean + demand_std * ε
    # 3) truncate at 0 by demand = max(0, raw_demand)
    raw_demand = demand_mean .+ demand_std .* randn(rng, n_customers, n_scenarios)
    demand_scenarios = max.(0.0, raw_demand)

    return (
        opening_cost = opening_cost,
        capacities = capacities,
        shipping_cost = shipping_cost,
        shortage_cost = shortage_cost,
        demand_scenarios = demand_scenarios,
    )
end
