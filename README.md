# Triplex Mud Pump Model

A first-principles MATLAB model of a **triplex drilling mud pump** that simulates pressure pulsation and detects **valve wear** from the discharge pressure signal.

![Valve health index](results/4_health_index_sweep.png)

## Why this project

Mud pumps are the heart of a drilling rig: they push drilling fluid down the drill string at high pressure, around 20 MPa (~3,000 psi). Their **valves and seats are the most common wear items**. A worn valve leaks, the pump loses efficiency, and pressure pulsation increases. That shakes equipment and adds noise to downhole telemetry.

Crews usually find worn valves by listening for knocking or by noticing a pressure drop. Both happen late. This project shows how a worn valve can be detected **early, from the pressure signal alone**.

## The model

| Part | Mechanical principle |
|---|---|
| Piston motion | Exact **crank-slider kinematics**, including connecting rod angularity |
| Pump flow | 3 single-acting cylinders, 120° apart; each delivers only on its discharge stroke |
| Discharge line | **Hydraulic capacitance** (mud compressibility + pulsation dampener) |
| Drill string and bit | Orifice flow: Q = K√P |
| Valve wear | One cylinder loses a fraction of each stroke through a leaking valve |
| Sensor | Pressure transducer with random noise |

**Pump:** 6.5 in liners, 12 in stroke, 100 strokes/min → about 517 gpm at 20 MPa.

## Key idea: the valve's fingerprint

With three identical cylinders spaced 120° apart, a healthy triplex pump only pulses at **3× pump speed** (and 6×, 9×…). The 1× and 2× components cancel out.

A worn valve breaks that symmetry and a new peak appears at **1× pump speed**. So:

> **Health Index = pressure amplitude at 1× ÷ amplitude at 3×**
>
> Healthy pump: about 0. It rises steadily as the valve wears.

![Pressure spectrum](results/3_pressure_spectrum.png)

## Results

| Valve leak | Volumetric efficiency | Mean pressure | Health Index (with dampener) |
|---|---|---|---|
| 0% (healthy) | 100% | 20.0 MPa | ~0.00 |
| 5% | 98.3% | 19.3 MPa | ~1.5 |
| 10% | 96.7% | 18.7 MPa | ~3.0 |
| 30% | 90.0% | 16.2 MPa | ~9.5 |

- At **5% valve leak**, mean pressure drops only ~3%, which is easy to miss or blame on something else. The Health Index jumps from 0 to about 1.5, which is impossible to miss.
- The **pulsation dampener** cuts peak-to-peak pressure swings by about 80% (≈4.9 → 1.0 MPa). It hides the problem from the gauge, but it makes the Health Index **more sensitive**, because it filters out the 3× component more than the 1×.
- Total flow from a triplex pump ripples by about **21%** of the mean, even when healthy. That's why dampeners are fitted.

![Pressure: healthy vs worn](results/2_pressure_healthy_vs_worn.png)

![Flow per cylinder](results/1_flow_per_cylinder.png)

## How to run

1. Open MATLAB (R2018b or newer; no toolboxes needed).
2. Set the current folder to this repository.
3. Run:

```matlab
mud_pump_model
```

The figures and `valve_wear_results.csv` are saved in `results/`. Runtime is a few seconds.

Try changing the pump speed `p.N`, the liner size `p.D`, the dampener `C_damp` or which cylinder is worn (`worn`) at the top of the script.

## Limitations and next steps

- Lumped (single-node) hydraulic model: no pressure waves travelling along the line
- Valve leak modelled as a simple loss per stroke
- [ ] Simulink block-diagram version of the same model
- [ ] Identify *which* cylinder is worn from the phase of the 1× component
- [ ] Add suction-side effects (cavitation, low charge pressure)

## Background

Built by a mechanical engineering student at Universiti Teknologi PETRONAS, combining machine dynamics, fluid mechanics and signal processing for drilling equipment.

## License

MIT
