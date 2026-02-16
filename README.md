# StochasticProgrammingWithOutlier.jl

A Julia package for two-stage stochastic programming with decision-dependent outlier handling.

The core model is implemented in a generic way (`FirstStageData` + `ScenarioData`), and SSLP is provided as a concrete adapter through `build_sslp_instance`.

## 1. Core Outlier-Aware Two-Stage Model

The package solves:

$
\min_{x \in X} \; f(x) + \frac{1}{N}\sum_{\omega=1}^N q_\omega
$

where scenario recourse value is

$
Q_\omega = \min\{c_\omega^\top y_\omega \mid T_\omega x + B_\omega y_\omega \ge h_\omega,\; y_\omega \in Y_\omega\}.
$

Outlier logic:

- lower and upper quantiles: $z_{\text{low}}, z_{\text{high}}$
- threshold: $\tau = \alpha (z_{\text{high}} - z_{\text{low}})$, default $\alpha=3$
- indicator: $o_\omega = 1 \iff Q_\omega \ge \tau$
- objective contribution:
  - $q_\omega = Q_\omega$ if $o_\omega = 0$
  - $q_\omega = M$ if $o_\omega = 1$

All logic is linearized as MILP constraints.

## 2. SSLP Mathematical Model

### Sets
- Facilities: $i \in \mathcal{I}$
- Customers: $j \in \mathcal{J}$
- Scenarios: $\omega \in \Omega$

### Parameters
- $F_i$: first-stage opening cost
- $K_i$: capacity of facility $i$
- $c_{ij}$: shipment cost
- $p_j$: shortage cost
- $d_{j\omega}$: demand of customer $j$ in scenario $\omega$

### Variables
- First stage: $x_i \in \{0,1\}$
- Second stage (per scenario):
  - shipment $s_{ij\omega}$
  - shortage $u_{j\omega}$

### Recourse constraints

$
\sum_j s_{ij\omega} \le K_i x_i, \quad \forall i,\omega
$
$
\sum_i s_{ij\omega} + u_{j\omega} \ge d_{j\omega}, \quad \forall j,\omega
$

### Recourse cost

$
Q_\omega = \sum_{i,j} c_{ij}s_{ij\omega} + \sum_j p_j u_{j\omega}.
$

## 3. Continuous vs MIP Recourse in SSLP

`build_sslp_instance` supports second-stage variable types:

- `shipment_var_type = :continuous | :integer | :binary`
- `shortage_var_type = :continuous | :integer | :binary`

So you can run both variants:

- LP recourse SSLP: `:continuous`
- MIP recourse SSLP: set one or both to `:integer` / `:binary`

Example (second-stage MIP):

```julia
instance = build_sslp_instance(
    opening_cost = data.opening_cost,
    capacities = data.capacities,
    shipping_cost = data.shipping_cost,
    shortage_cost = data.shortage_cost,
    demand_scenarios = data.demand_scenarios,
    shipment_var_type = :integer,
    shortage_var_type = :integer,
)
```

## 4. Random Data Generation Details

Random SSLP data is created by `generate_random_sslp_data`.

### Distributions used

- Opening costs:
  $
  F_i \sim \text{DiscreteUniform}\{35,\dots,65\}
  $
- Capacities:
  $
  K_i \sim \text{DiscreteUniform}\{45,\dots,80\}
  $
- Shipping costs:
  $
  c_{ij} \sim \text{Uniform}(2,8)
  $
- Shortage costs:
  $
  p_j \sim \text{Uniform}(20,28)
  $
- Demand generation:
  1. sample $\varepsilon_{j\omega} \sim \mathcal{N}(0,1)$
  2. set raw demand $\tilde d_{j\omega} = \mu + \sigma \varepsilon_{j\omega}$
  3. truncate at zero: $d_{j\omega} = \max(0, \tilde d_{j\omega})$

where `demand_mean = μ` (default 30.0) and `demand_std = σ` (default 7.0).

### Mean interpretation

- Raw demand mean is exactly $\mathbb{E}[\tilde d] = \mu$.
- Final demand uses zero-truncation (`max(0, ·)`), so
  $\mathbb{E}[d]$ is generally **greater than or equal to 0** and not exactly $\mu$.

## 5. Solver

- Default solver in `solve_instance` is **Gurobi**.
- You can override with another solver (e.g., HiGHS).

```julia
using HiGHS
sol = solve_instance(instance; optimizer = HiGHS.Optimizer)
```

## 6. Setup

```bash
julia --project=. -e 'using Pkg; Pkg.instantiate()'
```

Run tests:

```bash
julia --project=. -e 'using Pkg; Pkg.test()'
```

Run example:

```bash
julia --project=. examples/sslp_example.jl
```

## 7. Main API

- `OutlierParameters(...)`
- `SolverParameters(...)`
- `FirstStageData(...)`
- `ScenarioData(...)`
- `SPWOInstance(...)`
- `build_model(instance; optimizer=...)`
- `solve_instance(instance; optimizer=...)`
- `build_sslp_instance(...)`
- `generate_random_sslp_data(...)`
