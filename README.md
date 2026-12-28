# CFD-Informed Reinforcement Learning for Active Flow Separation Control

An investigation into CFD-informed active flow control over a NACA 0012 airfoil, with the longer-term goal of evaluating whether a reinforcement-learning controller can delay flow separation without sacrificing aerodynamic performance.

> **Current status — CFD baseline exercised; convergence unresolved.** The geometry → mesh → OpenFOAM workflow has been run and its outputs inspected. The committed CFD-001 case is a diagnostic baseline attempt, not a validated aerodynamic result. No active-flow-control actuator, controlled-flow case, surrogate environment, RL environment or trained policy is implemented yet.

**Research question:** Can a reinforcement-learning agent learn to delay aerodynamic flow separation using active flow control, while maintaining or improving aerodynamic efficiency?

**Portfolio research record:** [CFD-Informed Reinforcement Learning for Active Flow Separation Control](https://obedienceadara.vercel.app/research/cfd-informed-rl-flow-separation) · **Repository:** [ObedienceAdara/cfd-informed-rl](https://github.com/ObedienceAdara/cfd-informed-rl)

---

## 1. Current technical scope

The current implemented work is the unforced CFD foundation:

1. Prepare and inspect a nominal NACA 0012 airfoil geometry in FreeCAD.
2. Define the external-flow domain, local refinement and boundary-layer mesh in Gmsh.
3. Convert the mesh into an OpenFOAM case and configure the physical properties, boundary conditions and solver.
4. Run a laminar, steady-state SIMPLE calculation and record aerodynamic force coefficients.
5. Generate velocity, pressure, vorticity and wall-shear-stress outputs for inspection in ParaView.
6. Examine mesh quality, solver residuals and coefficient histories before accepting any baseline.

The active-control and reinforcement-learning stages are planned research, not completed implementation. The eventual control concept is an idealised synthetic-jet input; it is not yet a plasma-discharge or actuator-physics model.

## 2. CFD-001 reference condition

| Parameter | Value |
|---|---:|
| Airfoil | NACA 0012 |
| Chord, `c` | 0.25 m (250 mm) |
| Spanwise extrusion | 1.0 m (one cell; 2D `empty` front/back patches) |
| Freestream speed, `U∞` | 10 m/s |
| Kinematic viscosity, `ν` | 1.47 × 10⁻⁵ m²/s |
| Chord Reynolds number, `Re_c = U∞c/ν` | ≈ 170,068 (≈ 1.70 × 10⁵) |
| Angle of attack | 0° |
| Density used in the case | 1 kg/m³ |
| Solver | OpenFOAM Foundation 14 `incompressibleFluid` |
| Momentum-transport model | Laminar |
| Discretisation / pressure–velocity coupling | `steadyState` / SIMPLE |

The Reynolds number is calculated from the committed chord, freestream velocity and kinematic viscosity. The reference area is `A_ref = 0.25 m²` (0.25 m chord × 1.0 m span), the reference chord is 0.25 m, and the pitching-moment reference point is at quarter chord: `(0.0625, 0, 0) m`.

### Computational domain

The mesh bounding box recorded by OpenFOAM is:

- `x = −2.5 m` to `5.25 m`
- `y = −2.5 m` to `2.5 m`
- `z = 0 m` to `1 m`

This is approximately 10 chord lengths upstream of the leading edge, 20 chord lengths downstream of the trailing edge, and 10 chord lengths above and below the chord line.

### Boundary conditions

The imported mesh contains `inlet`, `outlet`, `farfield`, `airfoil` and `frontAndBack` patches. In the committed initial fields:

- `U`: freestream `(10 0 0)` on inlet, outlet and farfield; `noSlip` on the airfoil; `empty` on front/back.
- `p`: `freestreamPressure` on inlet, outlet and farfield; `zeroGradient` on the airfoil; `empty` on front/back.

These are the boundary conditions in the committed `0/U` and `0/p` files; any later case change should be documented against the actual run configuration.

## 3. Geometry and mesh

Geometry and mesh-generation files are under [`geometry/`](geometry/):

- `NACA0012_250mm.step` — FreeCAD-exported airfoil geometry.
- `naca0012_baseline.geo` — Gmsh baseline geometry and mesh definition.
- `naca0012.geo` — an additional Gmsh variant with different wake refinement and boundary-layer settings.
- `naca0012_baseline.msh` — ASCII Gmsh MSH 2.2 mesh. The same mesh is also stored in the CFD case directory.

The Gmsh definitions use cosine spacing along the NACA 0012 profile, local leading-edge/trailing-edge and wake refinement, and a boundary-layer field. The scripts are not identical: `naca0012_baseline.geo` specifies a 0.008 m wake size and 30 boundary-layer layers, whereas `naca0012.geo` specifies a 0.004 m wake size and 20 layers. Do not treat these definitions as interchangeable or assume either one generated a particular result without recording the mesh provenance.

### Imported mesh statistics

| Metric | Recorded value |
|---|---:|
| Points | 231,636 |
| Volume cells | 211,410 |
| Hexahedra | 19,074 |
| Prisms | 192,336 |
| Internal faces | 326,076 |
| Connected fluid regions | 1 |
| Maximum aspect ratio | 32.7262 |
| Maximum skewness | 0.6700 |
| Maximum non-orthogonality | 71.2498° |

### Mesh-quality status

`checkMesh -allGeometry -allTopology` passed topology and most geometry checks, but the committed log ends with **`Failed 1 mesh checks`**. It reports:

- One face above the 70° severe non-orthogonality threshold (maximum 71.2498°).
- Six faces with interpolation weight below 0.05 (minimum 0.035409).
- The VTK diagnostic exports place the flagged faces in the trailing-edge / immediate wake region.

The mesh is usable for diagnosing the case, but it is not quality-cleared. The local defects and their influence on the aerodynamic outputs still need to be investigated. See [`checkMesh_afterPatch.log`](experiments/CFD-001_Re170k_AoA0/logs/checkMesh_afterPatch.log), [`lowWeightFaces.vtk`](experiments/CFD-001_Re170k_AoA0/postProcessing/checkMesh/constant/lowWeightFaces.vtk) and [`nonOrthoFaces.vtk`](experiments/CFD-001_Re170k_AoA0/postProcessing/checkMesh/constant/nonOrthoFaces.vtk).


### Detailed trailing-edge mesh audit (28 December 2026)

A follow-up forensic audit has examined the flagged faces without changing the production mesh or rerunning the CFD solver. The 28 December audit commit added diagnostic cell-centre fields, face/cell sets and VTK exports; it did **not** modify the production mesh geometry or addressing files (`points`, `faces`, `owner`, `neighbour`), the Gmsh geometry, or the CFD solution.

#### Recorded mesh diagnostics

The committed `checkMesh -allGeometry -allTopology` log reports:

| Diagnostic | Result |
|---|---:|
| Minimum face interpolation-weight quality metric | 0.035409258 |
| Average face interpolation-weight quality metric | 0.48816422 |
| Faces below the 0.05 threshold | 6 |
| Maximum non-orthogonality | 71.24981° |
| Faces above 70° non-orthogonality | 1 |
| Minimum face-volume ratio | 0.027531825 |
| Average face-volume ratio | 0.95644075 |
| Cells recorded in `twoInternalFacesCells` | 510 |

The six flagged internal-face IDs are `21006`, `21062`, `21063`, `37856`, `37912` and `37913`. The separate maximum-non-orthogonality face is `326031`. The 510-cell set is a separate topology diagnostic and has not yet been shown to indicate defective cells.

The six low-weight faces are clustered around the trailing edge. Their reconstructed face-centre locations are approximately:

| Face IDs | x (m) | y (m) |
|---|---:|---:|
| 21006, 37856 | 0.250002 | ±0.0000148 |
| 21062, 37912 | 0.251519 | ±0.0104544 |
| 21063, 37913 | 0.251751 | ±0.0120522 |

The locations are approximately mirrored about the airfoil centreline. Reconstructed owner-to-neighbour displacement vectors have absolute alignment with their face normals between approximately 0.9756 and 0.9995. This angle/alignment diagnostic alone does not explain the low face-weight metric: it does not measure how the face centre divides the projected distances from the two neighbouring cell centres.

OpenFOAM's `writeCellCentres` post-processing function was used to create `1000/C` and its component fields. The `C` internal field contains 211,410 vectors, matching the mesh cell count. The face set files are retained under `constant/polyMesh/sets/`; corresponding visual exports are under `VTK/lowWeightFaces/` and `VTK/nonOrthoFaces/`.

#### Important distinction: checkMesh metric vs finite-volume interpolation weight

The OpenFOAM 14 source distinguishes two related quantities:

- In `meshCheck::checkFaceWeights`, the mesh-quality check forms projected distances using the face-area vector `Sf`, face centre `Cf`, owner centre `Co` and neighbour centre `Cn`:

  ```text
  dOwn = mag(Sf & (Cf - Co))
  dNei = mag(Sf & (Cn - Cf))
  wCheck = min(dOwn, dNei) / (dOwn + dNei + vSmall)
  ```

- In `surfaceInterpolation::makeWeights`, the finite-volume interpolation field stores an owner/neighbour-oriented coefficient. For the ordinary, non-degenerate internal-face projection branch, this is `dNei / (dOwn + dNei)`.

Consequently, for that ordinary branch, the checkMesh metric is approximately `min(wFV, 1 - wFV)`. It is a symmetric measure in the range 0–0.5, whereas the finite-volume interpolation coefficient is oriented by owner/neighbour ordering and lies between 0 and 1. The two should not be reported as though they were the same raw scalar field. The finite-volume implementation also contains a distance-based fallback for its degenerate-projection condition.

This source-level distinction changes the interpretation of the earlier alignment result: a face can have a well-aligned owner-to-neighbour vector and still have a low checkMesh weight if the face centre lies close to one cell centre in the projected-distance measure.

Source references: [OpenFOAM 14 mesh-quality implementation](https://github.com/OpenFOAM/OpenFOAM-14/blob/master/src/meshCheck/polyMeshCheck/polyMeshCheckQuality.C) and [OpenFOAM 14 finite-volume interpolation implementation](https://github.com/OpenFOAM/OpenFOAM-14/blob/master/src/finiteVolume/interpolation/surfaceInterpolation/surfaceInterpolation/surfaceInterpolation.C). The installed local source is being checked against these implementations, and an independent calculation from the case's actual mesh data is still pending. No per-face reproduced values are claimed in this README yet.

#### Mesh provenance and boundary mapping

A local comparison of the original and regenerated Gmsh MSH 2.2 files found 231,636 nodes and 635,382 elements in each. Node IDs and coordinates match exactly, and the element collections match when compared by element type, tags and canonical node connectivity. However, 540 element IDs are assigned to different node sets between the two files. This is an element-ID assignment difference; it is not evidence of a different overall element collection or topology. The original Gmsh generator version and full regeneration log are not available, so the historical reason for the ID reassignment is unresolved.

The Gmsh physical groups also reconcile with the imported OpenFOAM boundary-patch face counts: `frontAndBack` 422,820; `farfield` 310; `outlet` 100; `inlet` 100; and `airfoil` 642 (423,972 boundary faces in total).

#### Independent reproduction completed

The installed environment reports OpenFOAM Foundation 14, build `14-a4867fc914c1`. The source files inspected locally were:

- `$FOAM_SRC/finiteVolume/interpolation/surfaceInterpolation/surfaceInterpolation/surfaceInterpolation.C`
- `$FOAM_SRC/meshCheck/polyMeshCheck/polyMeshCheckQuality.C`
- `$FOAM_SRC/meshCheck/checkMesh.C`

A fresh `checkMesh -allGeometry -allTopology` run reproduced the recorded summary: minimum face-weight metric `0.035409258`, average `0.48816422`, and six faces below `0.05`. The utility exited with status 0 but still printed `Failed 1 mesh checks.`

To avoid relying on the eight-digit precision in the committed `1000/C` field, a separate diagnostic copy of the case was created under the locally ignored `runs/audit/` directory. Its temporary `controlDict` used `writePrecision 16`, and `writeCellCentres` generated a 211,410-cell centre field. The production case's mesh, fields and solver configuration were not changed by this precision step.

A standalone Python reconstruction then read the original mesh's `points`, `faces`, `owner`, `neighbour` and low-weight face set, together with the high-precision OpenFOAM cell centres. It triangulated each planar face polygon to reconstruct its area vector and centroid. The maximum planarity deviation across the six faces was only `5.421e-20 m`.

| Face | Owner | Neighbour | dOwn (m) | dNei (m) | checkMesh metric | FV coefficient |
|---:|---:|---:|---:|---:|---:|---:|
| 21006 | 10420 | 19351 | 1.247095089e-4 | 4.577973849e-6 | 0.035409258 | 0.035409258 |
| 21062 | 10448 | 19072 | 1.251740779e-4 | 2.422183529e-3 | 0.049138793 | 0.950861207 |
| 21063 | 10449 | 19073 | 1.252451840e-4 | 2.792366480e-3 | 0.042927298 | 0.957072702 |
| 37856 | 18870 | 19346 | 1.247095089e-4 | 4.577973849e-6 | 0.035409258 | 0.035409258 |
| 37912 | 18898 | 18927 | 1.251740779e-4 | 2.422183529e-3 | 0.049138793 | 0.950861207 |
| 37913 | 18899 | 18928 | 1.252451840e-4 | 2.792366480e-3 | 0.042927298 | 0.957072702 |

The reconstructed minimum is `0.035409258140`, differing from the rounded `checkMesh` log value by approximately `1.40e-10`. All six reconstructed values are below `0.05`. The independent result therefore agrees with `checkMesh` to the precision printed in its log.

The results also verify the relationship between the two quantities for these six faces: `min(wFV, 1-wFV)` agrees with the independently calculated `checkMesh` metric to floating-point precision. For faces 21062, 21063, 37912 and 37913, the owner-oriented FV coefficient is approximately 0.951–0.957, while the symmetric quality metric is approximately 0.043–0.049. The low checkMesh value therefore does **not** mean that the raw FV coefficient itself is necessarily near zero.

The projected distances show a marked imbalance across each affected face. This is consistent with the low symmetric quality metric, but it does not yet identify why the local cell geometry has produced that imbalance. In particular, the earlier owner-neighbour/face-normal alignment values of 0.9756–0.9995 do not rule it out: angular alignment and the ratio of the two normal-projected distances measure different geometric properties.

#### Current audit gate

The formula has been located in the installed source and the six checkMesh values have now been independently reproduced. The next investigation is to calculate the owner/neighbour cell-volume ratios for these six faces and inspect the nearby prism/boundary-layer and trailing-edge cell-size transitions. The separate set of 510 cells with two internal faces also remains to be interpreted. No mesh repair, mesh regeneration, grid-independence study or CFD validation has been completed as part of this audit.

## 4. Solver setup and recorded run

The CFD case is [`experiments/CFD-001_Re170k_AoA0/`](experiments/CFD-001_Re170k_AoA0/). Its committed setup uses:

- OpenFOAM Foundation 14, launched with `foamRun -solver incompressibleFluid`.
- Constant density and kinematic viscosity (`rho = 1`, `nu = 1.47e-05`).
- Laminar momentum transport.
- `ddtSchemes { default steadyState; }` and SIMPLE pressure–velocity coupling.
- Linear solver settings and SIMPLE residual-control targets in `system/fvSolution`.
- Force coefficients on the `airfoil` patch, with lift direction +Y, drag direction +X, pitch axis +Z, `magUInf = 10`, `lRef = 0.25`, `Aref = 0.25` and quarter-chord `CofR = (0.0625 0 0)`.

**Important:** the `Time = 0 … 1000` labels in this case are steady-state iteration indices / pseudo-time values, not 1,000 seconds of a physically transient simulation. The `steadyState` discretisation does not resolve time-dependent vortex shedding.

The committed `controlDict` sets `endTime = 1000`, writes volume fields every 100 iterations, and writes force coefficients every iteration. The run log ends normally at iteration 1,000, but reaching the configured limit is run completion—not proof of convergence.

## 5. Recorded aerodynamic results — diagnostic only

The committed [`forceCoeffs.dat`](experiments/CFD-001_Re170k_AoA0/postProcessing/forceCoeffs1/0/forceCoeffs.dat) contains 1,001 records, from iteration 0 through iteration 1,000. Its data columns are iteration, `Cm`, `Cd`, `Cl`, `Cl(f)` and `Cl(r)`.

### Last recorded iteration

| Coefficient | Value at iteration 1,000 |
|---|---:|
| Drag, `Cd` | 0.0173457 |
| Lift, `Cl` | 0.1220468 |
| Pitching moment, `Cm` | 0.0510777 |

These are the final values written by the unconverged run. They are **not accepted baseline coefficients** and must not be presented as validated or converged aerodynamic performance.

### Last-100-iteration statistics

The following descriptive statistics are recomputed from the 100 records at iterations 901–1,000. Standard deviations are population standard deviations over those records; they are not confidence intervals.

| Coefficient | Mean (901–1,000) | Standard deviation | Minimum | Maximum |
|---|---:|---:|---:|---:|
| `Cd` | 0.017194 | 0.001068 | 0.015095 | 0.019172 |
| `Cl` | 0.059802 | 0.048910 | 0.000556 | 0.161812 |
| `Cm` | 0.028261 | 0.029670 | −0.005749 | 0.088803 |

The lift and pitching-moment histories are especially unsettled. For a symmetric NACA 0012 at zero incidence with symmetric geometry and boundary conditions, near-zero lift and quarter-chord pitching moment are expected for a symmetric solution. The non-zero, changing values are a discrepancy to investigate—not evidence of a particular physical or numerical cause. The cause has not been isolated.

![Drag coefficient history from CFD-001](experiments/CFD-001_Re170k_AoA0/diagnostics/Cd_history.png)

![Lift coefficient history from CFD-001](experiments/CFD-001_Re170k_AoA0/diagnostics/Cl_history.png)

![Pitching-moment coefficient history from CFD-001](experiments/CFD-001_Re170k_AoA0/diagnostics/Cm_history.png)

### Solver diagnostics at iteration 1,000

Selected final linear-solver residuals from [`CFD-001.log`](experiments/CFD-001_Re170k_AoA0/logs/CFD-001.log):

| Equation solve | Initial residual | Final residual |
|---|---:|---:|
| `Ux` | 2.0081 × 10⁻³ | 1.6448 × 10⁻⁴ |
| `Uy` | 1.6098 × 10⁻² | 1.3328 × 10⁻³ |
| First pressure solve | 1.0109 × 10⁻¹ | 7.9493 × 10⁻³ |
| Second pressure solve | 9.3979 × 10⁻³ | 6.4348 × 10⁻⁴ |

Continuity errors at the same iteration were `sum local = 9.1773 × 10⁻⁵`, `global = 6.7306 × 10⁻⁷` and `cumulative = 6.3577 × 10⁻⁴`. A small signed global error alone does not establish convergence; it must be considered with local/cumulative errors, equation residuals and the aerodynamic histories.

**Baseline acceptance is therefore still open.** The force coefficients are not stationary over the final observation window, lift and moment remain asymmetric at nominal zero incidence, and the mesh check has unresolved warnings.

## 6. Flow-field outputs

The experiment stores velocity (`U`), pressure (`p`), face flux (`phi`), vorticity and wall-shear-stress outputs at selected iteration directories. The case also contains:

- `postProcessing/forceCoeffs1/0/forceCoeffs.dat` — integrated force and moment coefficient history.
- `postProcessing/wallShearStress/0/wallShearStress.dat` — wall-shear-stress patch statistics.
- `diagnostics/` — coefficient-history plots.
- `postProcessing/checkMesh/constant/` — VTK exports for flagged mesh regions.

The fields have been opened and inspected in ParaView. This demonstrates that the case can be visualised; it does not establish mesh independence, solver convergence or agreement with experiment. Wall-shear-stress output exists, but a verified separation point, reattachment point or separated-region metric has not yet been extracted.

## 7. Reproducing the current case

### Requirements

- Linux or WSL with **OpenFOAM Foundation 14** installed and its environment sourced.
- **Gmsh 4.15.2** if regenerating the mesh from the geometry definitions.
- **Python 3**, NumPy and Matplotlib for the coefficient plotting script.
- ParaView for flow-field inspection.

Source the OpenFOAM environment using the path appropriate to your installation. For example, an installation under `/opt/openfoam14` commonly uses:

```bash
source /opt/openfoam14/etc/bashrc
```

### Reimporting a Gmsh mesh: restore OpenFOAM patch types

After every `gmshToFoam` import, inspect `constant/polyMesh/boundary`. The Gmsh physical groups preserve patch names, but the OpenFOAM patch types must also be correct for this nominally 2D case. Before running the solver, confirm:

- `frontAndBack` has `type empty;`
- `airfoil` has `type wall;`
- `inlet`, `outlet` and `farfield` have `type patch;`

The corresponding `0/U` and `0/p` boundary entries must remain consistent: `empty` on `frontAndBack`, `noSlip` / `zeroGradient` on `airfoil`, and the configured freestream conditions on the external boundaries. Do not assume a regenerated mesh is ready for `foamRun` until these patch types have been checked. The committed CFD-001 `constant/polyMesh/boundary` file records the expected patch types.

### Check the committed mesh

From the repository root:

```bash
cd experiments/CFD-001_Re170k_AoA0
checkMesh -allGeometry -allTopology
```

The current committed mesh is expected to reproduce the warnings documented above. Do not interpret the presence of a completed `checkMesh` log as a clean mesh check.

### Run the current solver configuration

From the case directory:

```bash
foamRun -solver incompressibleFluid
```

This executes the committed laminar steady-state configuration up to its configured iteration limit. It is included to reproduce the diagnostic run, **not** as a validated production recipe. Do not assume that a run ending at iteration 1,000 has converged. Preserve the solver log and force-coefficient history when changing the case.

### Recreate the coefficient plots

From the repository root:

```bash
python3 src/postprocess/plot_force_coeffs.py experiments/CFD-001_Re170k_AoA0
```

The script reads `postProcessing/forceCoeffs1/0/forceCoeffs.dat` and writes `Cd_history.png`, `Cl_history.png` and `Cm_history.png` under the case's `diagnostics/` directory. Install NumPy and Matplotlib in the active Python environment if they are not already available.

### Inspect in ParaView

Open `experiments/CFD-001_Re170k_AoA0/CFD-001.foam` in ParaView and select the iteration directory to inspect the available fields. Use consistent colour ranges when comparing different iterations; otherwise visual differences can be misleading.

## 8. Research decisions and next validation gates

The next work should make the unforced CFD baseline defensible before introducing an actuator or learning algorithm.

1. **Resolve the mesh warnings.** Locate and inspect the six low-interpolation-weight faces and the face above 70° non-orthogonality. Correct the local trailing-edge / wake mesh and repeat the full mesh checks.
2. **Diagnose the zero-incidence asymmetry.** Compare geometry, mesh, boundary conditions, pressure and velocity fields across `y = 0`. Determine whether the asymmetry originates in setup, discretisation, convergence behaviour or the flow solution.
3. **Establish the flow regime.** The current case is laminar and steady-state at `Re_c ≈ 1.70 × 10⁵`. Assess whether the research question requires transition-sensitive or turbulent modelling and whether the flow is inherently unsteady. Do not select a turbulence model merely to force a preferred coefficient.
4. **Establish numerical sensitivity.** Run consistently defined coarse, medium and fine meshes. Compare `Cd`, `Cl`, `Cm`, surface pressure coefficient, wall-shear / skin-friction distribution and separation-related quantities.
5. **Validate the baseline.** Select NACA 0012 reference data with appropriately matched Reynolds number, Mach number, transition, surface condition and boundary conditions. Report differences and limitations rather than claiming validation from visual agreement.
6. **Define separation observables.** Establish a documented sign convention and robust separation/reattachment criterion from surface tangential wall shear, supported by pressure and flow-field evidence. Test sensitivity to mesh and physical model.
7. **Implement the actuator independently of RL.** Define and verify a reproducible active-flow-control boundary condition and compare unforced, fixed/open-loop actuation and conventional feedback before training a policy.
8. **Build the learning environment only after those gates.** Define state/observation extraction, bounded actions, control-update interval, reset behaviour, reward terms, episode termination and handling of failed CFD runs. Compare the learned policy against matched conventional baselines.

### Candidate control formulation (not implemented)

An idealised zero-net-mass-flux synthetic-jet command may be investigated in the form:

\[u_j(t) = A_j \sin(2\pi f_j t)\]

where `A_j` is the jet-velocity amplitude and `f_j` is the actuation frequency. This is a candidate boundary-condition input only. It does not resolve plasma discharge, actuator electrical/thermal dynamics or the full physical jet-generation mechanism. The observation vector, action bounds, reward and learning algorithm remain open design decisions.

## 9. Literature and validation references

The references below serve different purposes. They are not interchangeable validation datasets, and the conditions must be checked before comparing numerical values.

### 9.1 Low-Reynolds-number NACA 0012 flow physics

Nguyen, L., Golubev, V., Mankbadi, R., Yakhina, G. and Roger, M. (2021). **Numerical Investigation of Tonal Trailing-Edge Noise Radiated by Low Reynolds Number Airfoils.** *Applied Sciences*, 11(5), 2257.  
[https://doi.org/10.3390/app11052257](https://doi.org/10.3390/app11052257)

**Why it is relevant:** the study includes NACA 0012 cases at zero angle of attack and (Re_c = 180{,}000). It reports transitional flow at zero incidence and trailing-edge wake-vortex activity. Its laminar-separation-bubble table reports a bubble extending approximately from (x/c = 0.70) to (0.96) on both the suction and pressure sides for its (Re_c = 180{,}000), zero-degree case.

**How it should be used here:** use the nondimensional separation region, pressure/velocity behaviour and unsteady-flow observations as comparison points when diagnosing the present (Re_c \approx 170{,}068) case. Do not treat the reported bubble endpoints or frequencies as acceptance targets. The paper's high-fidelity ILES setup, freestream conditions and numerical resolution differ from this repository's current laminar, steady, 2D OpenFOAM case. The paper also compares 2D and 3D results and reports differences in the aft airfoil region where separation-driven fluctuations occur. It is evidence that a time-resolved check is warranted, not proof that the current solver setup will reproduce the paper.

### 9.2 NACA 0012 validation framework and comparison data

NASA Turbulence Modeling Resource (TMR). **2D NACA 0012 Airfoil Validation Case (2DN00).**  
[https://tmbwg.github.io/turbmodels/naca0012_val.html](https://tmbwg.github.io/turbmodels/naca0012_val.html)

**Why it is relevant:** the resource documents a recognised CFD validation workflow, nested grid families and experimental comparison data. It identifies lift, drag, surface pressure coefficient (C_p), and skin-friction coefficient (C_f) as quantities of interest, and provides (C_p(x/c)) and (C_f(x/c)) comparison material at zero angle of attack.

**Important condition mismatch:** the TMR case is an essentially incompressible, predominantly fully turbulent NACA 0012 benchmark at (Re_c = 6 \times 10^6), with a recommended (M = 0.15) for compressible solvers. Its NACA 0012 definition is also slightly modified to obtain a sharp trailing edge, and its farfield is placed roughly 500 chords away. This repository uses (Re_c \approx 1.70 \times 10^5), a different NACA coordinate closure convention, and a much smaller farfield domain. The TMR case is therefore a methodological reference and a later high-Reynolds-number comparison—not a direct coefficient target for CFD-001.

### 9.3 Active-flow-control motivation: plasma synthetic jets

Zong, H., van Pelt, T. and Kotsonis, M. (2018). **Airfoil flow separation control with plasma synthetic jets at moderate Reynolds number.** *Experiments in Fluids*, 59, Article 169.  
[https://doi.org/10.1007/s00348-018-2624-y](https://doi.org/10.1007/s00348-018-2624-y)

**Why it is relevant:** this experimental study investigates plasma synthetic-jet actuators at (Re_c = 1.7 \times 10^5), close to the Reynolds-number range targeted by this project. It reports how actuation frequency and actuator/separation-point positioning affect separation control.

**Important airfoil mismatch:** the experiment uses a **NACA 0015**, not a NACA 0012, and its reported control results are associated with high-incidence separated-flow cases. Use it to inform later actuator modelling, nondimensional actuation frequency, actuator placement and open-loop control experiments. Do not use its lift increments or stall-angle changes as direct predictions for the present NACA 0012 case.

### 9.4 NACA 0012 experimental-data context

McCroskey, W. J. (1987). **A Critical Assessment of Wind Tunnel Results for the NACA 0012 Airfoil.** NASA Technical Memorandum 100019.  
[https://ntrs.nasa.gov/citations/19880002254](https://ntrs.nasa.gov/citations/19880002254)

This report is useful background when selecting and interpreting experimental NACA 0012 datasets. Individual experiments still need to be screened for Reynolds number, Mach number, transition trips, surface condition, tunnel interference and dimensionality before their values are used for comparison.

**Reference-use rule:** every comparison in a future validation report must state the source's airfoil definition, Reynolds number, Mach number, angle of attack, transition/roughness assumptions, dimensionality and numerical/experimental method. A similar Reynolds number alone does not make two datasets directly equivalent.

Software citation metadata for this repository is provided in [CITATION.cff](CITATION.cff).
## 10. Repository layout

```text
cfd-informed-rl/
├── experiments/
│   └── CFD-001_Re170k_AoA0/
│       ├── 0/                  # initial fields
│       ├── constant/           # physical properties and converted mesh
│       ├── system/             # OpenFOAM solver and function-object setup
│       ├── postProcessing/     # force, wall-shear and mesh diagnostics
│       ├── diagnostics/        # coefficient plots
│       └── logs/               # solver, mesh and conversion logs
├── geometry/                   # STEP, Gmsh definitions and source mesh
└── src/
    └── postprocess/
        └── plot_force_coeffs.py
```

## 11. Current limitations — explicit

- CFD-001 did not establish steady-state convergence; it reached its configured 1,000-iteration limit.
- The committed mesh check reports six low-interpolation-weight faces and one face above 70° non-orthogonality.
- The zero-incidence lift and quarter-chord pitching-moment discrepancy remains unexplained.
- No grid-independence study, accepted aerodynamic baseline or experimental validation is available.
- The current model is a laminar, steady-state, nominally two-dimensional calculation; it does not establish transition or transient flow behaviour.
- No quantitative separation or reattachment location has been validated.
- No active-flow-control actuator, controlled-flow comparison, surrogate model, RL environment, trained agent or RL performance result is implemented.

These limitations define the present development stage. They should be updated only when the corresponding evidence exists.

## License

This repository is distributed under the [Apache License 2.0](LICENSE).
