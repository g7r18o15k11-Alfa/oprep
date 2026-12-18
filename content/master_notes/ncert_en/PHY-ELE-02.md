# 1.2 Electric Current

> This is a **Master Note**: A compilation of the essence of all **NCERT Class 6 to 12** books on this topic and facts asked in **previous competitive exams** (from 10th-level to graduate-level — Constable, Sub-Inspector, SSC, Railways, BPSC, UPSC). Where sources differ, the **NCERT** is considered the standard.

Electric current is the backbone of the entire study of electricity: circuits, current-potential difference-resistance, Ohm's law, series-parallel combinations, power and bills, and household wiring and fuses. Every section includes formulas, units, and solved examples. Topics like conductors-insulators, fuses, and kWh are asked directly from Constable to UPSC Prelims, so remember the conditions along with the formulas.

## 1. Electric circuit basics

Every question about electricity starts with a circuit. First, ensure you understand when current flows and when it does not.

- **Cell** converts chemical energy into electrical energy; it stops working when the chemicals inside are exhausted. It is the source in torches, clocks, and radios. The **metal cap is the positive (+)** terminal. (UPPSC 2019, CPO 2017)
- Connecting two or more cells such that the **positive** terminal of one is connected to the **negative** terminal of the next is called a **battery**. In a cell symbol, the **long line is the positive** and the **short thick line is the negative** terminal. The + and − signs in cell-holder compartments are there to ensure this connection is correct. (SSC Scientific Assistant (IMD) 2017)
- Both cells and bulbs have two terminals; there is a thin **filament** inside the bulb. The complete path of current between the two terminals of a cell is called an **electric circuit**, and the bulb glows only when current flows through this path.
- The **conventional direction** of current in a circuit is taken from the **+ to the −** of the cell. If there is a break anywhere in the circuit, even if the bulb's filament breaks (**fused bulb**), the current stops and the bulb does not glow.
- A **switch** is a simple device that completes or breaks the circuit. In **ON**, the circuit is complete and the bulb glows; in **OFF**, there is a gap in between. **Connecting wires** are used to connect devices.
- **Caution:** Never connect both terminals of a cell directly with a wire without a bulb or switch, otherwise the chemicals will be exhausted quickly and the cell will become useless. Perform experiments only with cells, not with household mains, generators, or inverters.

| Circuit Component | Function | In Circuit Diagram |
|---|---|---|
| Cell / Battery | Driving current by providing potential difference | Long (+) and short thick (−) line (SSC Scientific Assistant (IMD) 2017) |
| Key / Switch | Completing or opening the circuit | Separate symbols for open and closed |
| Connecting wire | Connecting components | Straight line; junction point and crossing without junction are different |
| Bulb, resistor | Utilizing / opposing current | Different symbols (NTPC 2022) |
| Ammeter, voltmeter | Measuring current and potential difference | Different symbols (CDS 2022) |

> **Remember**
> - Current flows only when the **conductive connection is closed** in the circuit. If any joint in the circuit is broken, the entire circuit fails. This is why a bulb stops glowing as soon as its filament breaks.

## 2. Electric current

Current is the rate of flow of charge. Its definition, unit, and the actual motion of electrons inside a wire are all favorite topics for exams.

| Quantity | Formula / Definition | SI Unit | Nature |
|---|---|---|---|
| Electric charge (Q) | 1 C ≈ charge of 6 × 10¹⁸ electrons; e = 1.6 × 10⁻¹⁹ C | Coulomb (C) | Scalar |
| Electric current (I) | **I = Q/t**; rate of flow of charge | Ampere (A); 1 A = 1 C/s | Scalar; SI base unit (Bihar Police SI 2025, Bihar Police Constable 2024, BPSC 2019 +3) |
| Small currents | 1 mA = 10⁻³ A; 1 μA = 10⁻⁶ A | mA, μA | — |
| Current density (j) | j = I/A; j = nqv_d | A m⁻² | Depends on charge carriers |

- The **direction** of current is conventionally taken as the direction of flow of positive charge, whereas **electrons** moving in a metal are **negatively charged** and flow in the **opposite direction**. This convention was established because the electron was not discovered at the time of the discovery of current.
- Current in metals is formed by the flow of **free electrons**. In electrolytes, both positive and negative ions move, and in ionized gas, electrons and positive ions move. This can be compared to water flowing in a river. (CHSL 2017)
- A current-carrying wire remains **electrically neutral overall**, because positive ions equal to the flowing electrons remain stationary in the wire. Sound signals in telephone lines also travel in the form of current in this manner. (Bihar Police Constable 2018, CGL 2013, MTS 2013 +1)
- **1 μA** current means approximately **6.25 × 10¹²** electrons passing through a cross-section per second (10⁻⁶ ÷ 1.6 × 10⁻¹⁹). (Bihar Police SI 2002)
- Orders of magnitude of current: about 1 A in household appliances, thousands of A in average lightning, and a few μA in nerves. Current is **scalar**; the arrow is only a direction indicator; sometimes if the current comes out negative in a calculation, it means the direction is opposite to the arrow.

> **Formulas for current**
> - **I = Q/t**; Q = It. Q in Coulombs, t in seconds, I in Amperes.
> - **Instantaneous current** I = ΔQ/Δt (Δt → 0); **I = nev_dA**, where n is free electrons per unit volume, v_d is drift speed, A is cross-sectional area.

> **Solved example: Charge and number of electrons**
> - Question: A current of 2 A flows through a wire for 5 minutes. What is the charge and the number of electrons?
> - t = 5 × 60 = 300 s; Q = It = 2 × 300 = 600 C.
> - Electrons = 600 ÷ (1.6 × 10⁻¹⁹) = 3.75 × 10²¹. Answer: **600 C; 3.75 × 10²¹ electrons**.

- **Drift speed**: In the absence of an electric field, electrons undergo thermal motion in random directions and their **average velocity is zero**. As soon as a field is applied, they get a slight average shift opposite to the field; this is drift. This speed is very low, on the order of about **1 mm s⁻¹**.
- Then how does the bulb glow instantly? Because the electric field spreads throughout the wire at the **speed of light** (3 × 10⁸ m s⁻¹) and electrons everywhere start moving simultaneously; no electron has to wait to reach from end to end.
- In a copper wire at 1.5 A current, the drift speed is about **1.1 mm s⁻¹**. This is ~10⁻⁵ times the thermal speed of the electron (about 2 × 10² m s⁻¹ for copper atoms) and ~10⁻¹¹ times the speed of the field; such a large current is obtained even with such low speed because the number of free electrons is **very high** (~10²⁹ m⁻³).
- **v_d = eEτ/m**: τ is the average time between two successive collisions (**relaxation time**). After a collision, the electron loses its drift motion and is accelerated again, so an average steady drift speed is obtained. The unit of **mobility** μ = v_d/E is m² V⁻¹ s⁻¹ and it is a positive quantity.

> **Confusion: Direction of current and electrons**
> - **Standard answer:** The direction of current is from the positive to the negative terminal; electrons move in the opposite direction. Writing the direction of electron flow as the 'direction of current' is an exam trap.
> - **Definition of Ampere:** **Old NCERT data:** Ampere was determined by the magnetic force between two parallel wires. **Official new data** (BIPM, SI redefinition, 20 May 2019): Ampere is now determined by the fixed value of the elementary charge e = 1.602176634 × 10⁻¹⁹ C — this is the new standard, so this will be considered in the exam. If the old option only contains the definition with the force between wires, choose that. In calculations, 1 A = 1 C/s is still used.
> - Electrons are **not consumed**; what is consumed in the circuit is **energy**.

## 3. Potential difference, cell and emf

Charges move only when there is a potential difference. This section is an introductory sheet on potential difference, emf, and internal resistance.

| Quantity | Definition / Formula | SI Unit | Measuring Instrument |
|---|---|---|---|
| Potential difference (V) | Work done in moving a unit charge from one point to another; **V = W/Q** | Volt (V); 1 V = 1 J/C | Voltmeter (in parallel) (Bihar Police SI 2019, NTPC 2017) |
| Electromotive force (ε, emf) | Potential difference between both electrodes of a cell in an open circuit | Volt (V) | Potentiometer |
| Internal resistance (r) | Resistance of the electrolyte of the cell; **zero** in an ideal cell | Ohm (Ω) | — (UPPSC 2013) |

- Just as water flows in a pipe only when there is a **pressure difference** at both ends, charge flows in a wire only when there is a **potential difference**. The chemical reaction inside the cell maintains the potential difference between the terminals even when no current is drawn, and chemical energy is consumed when current flows. (UPPSC 2019)
- The unit of potential difference, **volt**, is named after the Italian scientist **Alessandro Volta**; 1 V is when 1 J of work is done in moving 1 C of charge. Work done in moving charge Q through a potential difference V is **W = VQ**. (Bihar Police SI 2019, NTPC 2017)
- **Electromotive force** (emf) has 'force' in its name but it is **not a force, it is a potential difference**; think of it as the potential difference of a cell that is available between the terminals when the circuit is open. Emf is measured using a **potentiometer**.
- Terminal voltage decreases when current is drawn: **V = ε − Ir**; **I = ε/(R + r)**. If external resistance is zero, maximum current **ε/r** is obtained. The internal resistance of a dry cell is much higher than that of a normal electrolytic cell; if ε ≫ Ir, then r is considered negligible.
- Units at a glance: The unit of resistance is **ohm**, potential difference is **volt**, charge is **coulomb**, and magnetic field is **tesla**.
- The initial voltage of **AA batteries** in household gadgets is **1.5 V**. A battery is a device that converts chemical energy into electrical energy. (UPPSC 2019)

> **Solved examples: Charge and emf**
> - (1) Work done in moving 5 C charge at 6 V potential difference W = VQ = 6 × 5 = **30 J**.
> - (2) Cell ε = 3 V, r = 1 Ω, external R = 5 Ω: I = 3/(5 + 1) = 0.5 A; terminal voltage V = ε − Ir = 3 − 0.5 × 1 = **2.5 V** (Check: IR = 0.5 × 5 = 2.5 V).

> **Common confusion: emf vs terminal voltage**
> - **Emf** is the potential difference without current, and **terminal voltage** is the reduced value when current is drawn, V = ε − Ir. In an ideal cell (r = 0), both are equal.

## 4. Conductors, insulators, semiconductors, superconductors

Which material allows current to flow and which does not is a direct question in every exam. Here is the list of materials and the reasons.

- Materials that allow current to flow through them are **conductors**; those that do not are **insulators**, in which electrons do not move easily and resistance is almost infinite. (NDA 2017, SSC CPO (SI & Intelligence Officer) 2012)
- Materials between the two are **semiconductors**, such as silicon, germanium, and gallium arsenide. In **ascending order of conductivity**, they are insulator < semiconductor < metal. (CAPF 2013)
- **Metals are shiny conductors**, which is why wires are made of metals like copper and aluminium. Rubber, plastic, and wood do not allow current to flow; thermocol is an insulator.
- Metals, human/animal bodies, and the Earth have free electrons, so they are conductors; non-metals like glass, porcelain, nylon, and wood offer high resistance. (NDA 2008)
- In liquids, **lemon juice, vinegar, tap water** (due to dissolved mineral salts), and **salt water** are good conductors, but **distilled water** is not a conductor. It becomes a good conductor as soon as salt is dissolved. Conducting liquids are mostly solutions of acids, bases, or salts.
- A **tester** is made for testing. A bulb-based tester does not light up with weak current, so a magnetic needle or **LED** tester is made; the **long wire of the LED** is connected to the positive terminal, and it lights up even with low current.
- Under special conditions, most materials allow current to flow (current flows through air during lightning), so it is more acceptable to say **good conductor / poor conductor** instead of 'conductor/insulator'. This is why touching appliances with wet hands is dangerous.
- Mercury is a liquid metal and is a **good conductor**, not an insulator. Gold is also a good conductor. (CGL 2020)

| Material | Category | Note |
|---|---|---|
| Silver | Best conducting metal | Higher conductivity than copper, aluminium, lead; copper follows it (HPSC 2021, BPSC 2019, SSC JE 2018 +10) |
| Copper | Very good conductor | Better than iron, nickel, chromium, nichrome, silicon, ceramic; used in wires (NTPC 2026, Bihar Police Constable 2023, CGL 2016 +1) |
| Graphite | Conductor | Allotrope of carbon, good conductor even in solid form (Bihar Police Constable 2020, CPO 2004, CPO 2003) |
| Glass, ebonite, plastic | Insulator | Resistivity of ebonite is the highest in the list above (Bihar Police Constable 2026, Bihar Police Constable 2020, SSC JE 2018 +1) |
| Diamond | Insulator | No free electrons (CGL 2016) |
| Mica | Insulator | Good conductor of heat |
| Mercury, gold, human body | Good conductor | — (CGL 2020, NDA 2008) |
| Distilled water | Not a conductor | Salt water, vinegar, lemon juice are conductors |

- The resistivity of a **semiconductor** **decreases** with an increase in temperature and also decreases by adding small impurities (**doping**). An extra electron from a pentavalent impurity creates an **n-type** semiconductor. A solar cell is an efficient photodiode that converts light energy into electricity.
- Order of magnitude (rough indication only): ρ of metal ~10⁻² to 10⁻⁸ Ω m, σ of semiconductor ~10⁵ to 10⁻⁶ S m⁻¹, ρ of insulator ~10¹¹ to 10¹⁹ Ω m.
- The conductivity of a metal depends on the **nature of the metal, valence electrons per atom**, and **temperature**, and it **decreases** with an increase in temperature.

> **Superconductor**
> - A material whose resistance becomes **suddenly zero** at a very low temperature is a **superconductor**, and this phenomenon is **superconductivity**. **Lead** behaves like a superconductor at very low temperatures.
> - A superconductor is **perfectly diamagnetic** (magnetic permeability is considered zero). The first theoretical description of superconductivity is the London theory by the **London brothers**.
> - **High-temperature superconductors** are mainly ceramic oxides (such as copper oxide-based compounds) and show this property even up to about **150 K**; earlier, only metals and alloys were considered superconductors at ~0–15 K.

> **Trick: Ladder of conductivity**
> - **Insulator < Semiconductor < Metal < Superconductor** (order of increasing conductivity). The order of resistivity is the reverse of this.

## 5. Resistance and resistivity

Resistance depends on the size of the wire, while resistivity depends only on the material and temperature. The difference between these two and calculations based on R = ρl/A are asked repeatedly.

| Quantity | Definition / Formula | SI unit | Depends on |
|---|---|---|---|
| Resistance (R) | Opposition to charge flow in a conductor; R = V/I = ρl/A | Ohm (Ω) | Length, cross-sectional area, material, temperature (CGL 2023, NTPC 2022, CHSL 2012 +2) |
| Resistivity (ρ) | Characteristic property of a material; ρ = RA/l | Ohm-meter (Ω m) | Nature of material and temperature; **not on l, A, density** (BSSC 2022, NDA 2022, BPSC 2020 +4) |
| Conductivity (σ) | σ = 1/ρ | Siemens per meter (S m⁻¹) | Material, temperature (NDA 2015) |
| Conductance (G) | G = 1/R | mho = **siemens** (S) | — (MTS 2013) |

> **Resistance formulas**
> - **R = ρ l/A**: l is length, A is cross-sectional area; R ∝ l and R ∝ 1/A.
> - **Length doubled** → R doubled; **increasing thickness (area)** decreases R.
> - **ρ_T = ρ₀[1 + α(T − T₀)]**: α is temperature coefficient (dimension temperature⁻¹), positive for metals; linear only in a limited temperature range.
> - **ρ × σ = 1** for every material (both are reciprocals of each other); unit of R is Ω, ρ is Ω m, σ is S m⁻¹.

- **Caution:** The **resistivity** of all wires of the same material remains the same, whether the wire is long or thick; only the **resistance** changes. If two wires of the same length and volume have different resistances, they are made of **different materials**. (NDA 2016, NDA 2011, NDA 2010)
- **Conductors** have low resistivity: 10⁻⁸ to 10⁻⁶ Ω m for metals and alloys, while insulators like rubber and glass are in the order of 10¹² to 10¹⁷ Ω m. The ρ of ebonite is higher than that of glass, copper, silver, and nichrome. (NTPC 2026, Bihar Police Constable 2026)
- **Resistance of a metal increases with temperature** and electronic conductivity decreases because collisions increase and relaxation time decreases in a hot metal. The opposite happens in semiconductors and insulators: as temperature increases, the number of charge carriers increases so much that resistivity decreases. (Bihar Police Constable 2025)
- **Manganin** or **constantan** (alloys of Cu and Ni) are used for **standard resistors** because their resistivity hardly changes with temperature; temperature dependence is also very weak in nichrome. (CDS 2015)
- The resistivity of alloys is higher than that of their constituent metals and they do not burn (oxidize) easily at high temperatures, which is why heating elements of **irons and toasters** are made of alloys; the bulb **filament** is made of **tungsten**; transmission wires are made of **copper or aluminium**. Copper is used in domestic wiring because its resistivity is very low.
- **Conductivity of solutions:** For ionic solutions **κ = G*/R** (cell constant G* = l/A = Rκ) and **molar conductivity Λm = κ/c** (unit S m² mol⁻¹); conductivity decreases on dilution because the number of ions decreases. In measurement, a conductivity cell with platinized Pt electrodes is operated in a Wheatstone bridge using an ac (audio frequency) source.
- Example: If the conductivity of 0.1 mol L⁻¹ KCl is 1.29 S m⁻¹ and the cell resistance is 100 Ω, then the cell constant is 129 m⁻¹; if the resistance of 0.02 mol L⁻¹ KCl in the same cell is 520 Ω, then κ = 129/520 = 0.248 S m⁻¹ and Λm = 0.248/20 = 124 × 10⁻⁴ S m² mol⁻¹.
- **Toaster example:** α of nichrome = 1.70 × 10⁻⁴ °C⁻¹; element resistance at 27 °C is 75.3 Ω, and at 230 V with 2.68 A current, the steady resistance is 230/2.68 = 85.8 Ω, meaning temperature ≈ 847 °C. **Resistance thermometer:** Platinum wire 5 Ω (freezing point), 5.23 Ω (steam point) and at 5.795 Ω, temperature = (0.795/0.23) × 100 ≈ 345.65 °C.
- A **resistor** is a two-terminal passive component that provides resistance in a circuit. The resistance of a cylindrical resistor does not depend on the current flowing through it. (NTPC 2022, NDA 2017)

| Material (20 °C) | ρ (Ω m) | Category |
|---|---|---|
| Silver | 1.60 × 10⁻⁸ | Conductor, lowest (HPSC 2021, BPSC 2019, SSC JE 2018 +10) |
| Copper | 1.62 × 10⁻⁸ | Conductor |
| Aluminium | 2.63 × 10⁻⁸ | Conductor |
| Tungsten | 5.20 × 10⁻⁸ | Conductor (bulb filament) |
| Iron / Mercury | 10.0 × 10⁻⁸ / 94.0 × 10⁻⁸ | Conductor |
| Manganin / Constantan | 44 × 10⁻⁶ / 49 × 10⁻⁶ | Alloy |
| Nichrome | 100 × 10⁻⁶ | Alloy, heating element |

> **Solved examples: R = ρl/A**
> - (1) 10 m copper wire, A = 1 mm² = 10⁻⁶ m², ρ = 1.62 × 10⁻⁸: R = (1.62 × 10⁻⁸ × 10)/10⁻⁶ = **0.162 Ω**.
> - (2) Resistance of a wire is 8 Ω. Wire of same material, length doubled and area also doubled: R = 8 × 2/2 = **8 Ω**. Length doubled and area halved: R = 8 × 2 × 2 = **32 Ω**.
> - (3) Stretch a 10 Ω wire to double its length (volume is same, so area is halved): R = 10 × 2 × 2 = **40 Ω**.

> **Common confusion: R changes, ρ does not**
> - Stretching, cutting, or thickening a wire changes **R**, not **ρ**. ρ changes only when the material or temperature changes.
> - **Old name:** The unit of conductance was earlier called **mho**; now it is **siemens**; both are the same.

> **Trick: Stretching a wire**
> - If volume remains constant, increasing length n times makes the area 1/n, so **R becomes n² times** (double length → R becomes four times).

## 6. Ohm's law

V = IR is the most used formula, but exams ask when it applies and when it does not. Here are both sides.

- **Georg Simon Ohm** discovered the relationship between current and potential difference in a metal wire (**1827**). **Ohm's Law:** If conditions like temperature remain constant, the potential difference across the ends of a conductor is **proportional** to the current flowing through it: **V ∝ I**, that is, **V = IR**. (Steno 2017, CPO 2016)
- The V–I graph is a **straight line passing through the origin** and V/I (= R) remains constant. In the experiment, a **nichrome** wire (alloy of nickel, chromium, manganese, and iron) and 1.5 V cells are used.
- **Ohm (Ω)** is the SI unit of resistance: 1 Ω = 1 V/1 A, i.e., volt per ampere. If 1 A current flows at 1 V, the resistance is 1 Ω. (NTPC 2026, NTPC 2022, Bihar Police SI 2019 +2)
- V = IR **defines resistance**; this gives R = V/I. This is the definition of resistance for any device, but **Ohm's Law** is only the claim that R remains constant. (NDA 2013)
- Ohm's Law applies to **metallic conductors**: **metals like silver are ohmic** conductors, while **germanium and silicon** are semiconductors. (Bihar Police Constable 2020, CGL 2016, CHSL 2013)
- At **constant potential difference**, doubling the resistance makes the current **half** (I = V/R); at constant V, halving the length of the wire halves the resistance and makes the current **double**. (UPSC 2023)
- **Rheostat** is a variable resistor that controls current by changing the circuit resistance without changing the source voltage; the **regulator** of a fan does the same. **Direct current (DC) can be controlled by resistance**. (NTPC 2025, CPO 2009, NDA 2008)

> **Ohm's Law formulas**
> - **V = IR**; **I = V/R**; **R = V/I**: V in volts, I in amperes, R in ohms.
> - Microscopic form: **E = ρj** (i.e., j = σE); **σ = ne²τ/m**, **ρ = m/(ne²τ)**. A material is ohmic when ρ does not depend on the magnitude and direction of the applied field.

> **Solved examples: V = IR**
> - (1) 12 V battery connected to a 4 Ω resistor: I = 12/4 = **3 A**. If potential difference is increased to 18 V, then I = 18/4 = **4.5 A**.
> - (2) Resistance of a bulb drawing 3 A from an 18 V battery is R = 18/3 = **6 Ω**.
> - (3) Resistance of a conductor giving 2 A current at 8 V is 4 Ω; if resistance is doubled (8 Ω), then current at 8 V = 8/8 = **1 A**, i.e., half.

## 7. Limits of Ohm's law; AC through resistor

Ohm's Law is not a fundamental law of nature; many important devices do not follow it.

| Type | What happens | Example |
|---|---|---|
| Ohmic | Linear relationship between V and I; R is constant | Metals like silver, standard resistors (Bihar Police Constable 2020, CGL 2016, CHSL 2013) |
| Non-ohmic (a) | V is not proportional to I | Rectifiers (partial), materials in extremely strong fields (NDA 2019) |
| Non-ohmic (b) | Relationship depends on the sign (direction) of V | **Semiconductor junction-diode** (NDA 2018, NDA 2008) |
| Non-ohmic (c) | Multiple values of V for a single I | Gallium Arsenide (GaAs) |

- **Even all homogeneous materials** do not follow Ohm's law in very strong electric fields; in moderate fields, conductors like silver and pure or impure germanium do follow it. (NDA 2019)
- In **alternating current (ac)**, Ohm's law applies even to a pure resistor, and voltage and current remain in **same phase**. The average current in one cycle is zero, yet due to Joule heating (i²R), the average power is **not zero**.
- The effective value of ac is **rms** (root-mean-square): **I_rms = i_m/√2 ≈ 0.707 i_m** and **V_rms ≈ 0.707 v_m**. The 220 V ac in homes is stated in this rms value; its peak value is approximately **311 V**. 1 A of ac is that current which produces the same average heating effect as 1 A dc.

> **Solved Example: rms and peak values**
> - The peak value of an ac source is 200 V: V_rms = 200 × 0.707 ≈ **141.4 V**. If it is connected to a 100 Ω resistor, then I_rms = 141.4/100 ≈ **1.41 A**, and average power P = I²R = (1.414)² × 100 = **200 W**.

> **Common Confusion: V = IR and Ohm's law are not the same**
> - **V = IR applies to everything** (definition of resistance); but **Ohm's law** applies only when the V–I graph is a straight line. One can calculate R for a diode using V = IR, but it does not follow Ohm's law.

## 8. Measuring instruments

Which instrument is connected in which order and what its resistance should be is asked directly.

| Instrument | Measures | Connection order | Ideal resistance |
|---|---|---|---|
| Ammeter | Electric current (dc or ac) | In **series** | Very **low** (CDS 2022) |
| Voltmeter | Potential difference between two points | In **parallel** | Very **high** (NTPC 2025) |
| Ohmmeter | Electrical resistance | — | — |
| Potentiometer | emf of a cell | — | — |
| Galvanometer | Presence of very low current (detector) | — | Not an instrument to measure resistance (BPSC 2022) |

- **Galvanometer → Voltmeter:** Connect **high resistance** in **series** with it; **Galvanometer → Ammeter:** Connect a very **low value** **shunt** in **parallel** to the coil, so that most of the current passes through the shunt. (CGL 2016)
- A galvanometer gives full-scale deflection at µA order current and its resistance is large, so placing it directly in series in a circuit would change the circuit current. Upon applying a shunt, the equivalent resistance remains approximately equal to the shunt (R_G r_s/(R_G + r_s) ≈ r_s).
- For a **voltmeter**, a large resistance R is connected in series with the galvanometer; the total resistance R_G + R ≈ R remains very high so that very little current passes through it. The disturbance in the circuit by the measuring instrument is usually kept **less than 1%**.
- In the **Ohm's law experiment**, the ammeter is connected in series and the voltmeter in parallel.

> **Conversion of Galvanometer**
> - **Ammeter:** Shunt r_s in parallel; R_eff = R_G r_s/(R_G + r_s) ≈ r_s (R_G ≫ r_s).
> - **Voltmeter:** R in series; total resistance R_G + R ≈ R.

> **Solved Example: Effect of meters**
> - In a circuit with a 3 V source and a total external resistance of 3 Ω, if a 60 Ω galvanometer is connected in series, the total is 63 Ω, I = 3/63 ≈ **0.048 A**. If we make it an ammeter with a 0.02 Ω shunt, then total ≈ 3.02 Ω and I = 3/3.02 ≈ **0.99 A**; with an ideal ammeter it would be **1.00 A**.

> **Remember**
> - **Ammeter in series (low R), voltmeter in parallel (high R).** A sensitive galvanometer keeps the pointer in the middle of the scale at zero-deflection as a detector.

## 9. Series and parallel combinations

The difference between series and parallel, equivalent resistance, and the distribution of current-voltage are the roots of all combination problems.

| Aspect | Series | Parallel |
|---|---|---|
| Connection | One end of one to the next, only one path | Ends of all connected to two common points X, Y |
| Current | **Same in all** | Total current divides into branches |
| Potential difference | Divides, **V ∝ R**; V = V₁ + V₂ + V₃ | **Same across all** (Bihar Police Constable 2026, SSC JE 2018, Bihar Police Constable 2012) |
| Equivalent resistance | R_s = R₁ + R₂ + R₃; **increases** | 1/R_p = 1/R₁ + 1/R₂ + 1/R₃; **decreases** (CPO 2017, CGL 2016) |
| Equivalent vs individual | **Greater** than the largest | **Less** than the smallest (NDA 2016) |
| If one component breaks | Entire circuit closes | Other branches continue to work |
| Brightness of bulbs | Identical bulbs dim | Identical bulbs brighter than in series (UPPSC 2021) |

> **Formulas for combination**
> - **Series:** R_s = R₁ + R₂ + R₃; current I in all; V_i = IR_i; **voltage-division** V₁:V₂ = R₁:R₂.
> - **Parallel:** 1/R_p = 1/R₁ + 1/R₂ + 1/R₃; for two resistors **R_p = R₁R₂/(R₁ + R₂)**; branch-currents I_i = V/R_i, and **I = I₁ + I₂ + I₃**.
> - **n identical resistors r:** in series **nr**, in parallel **r/n**.

- In a series combination, the potential difference across each resistor is proportional to its resistance. If 5 Ω and 10 Ω are in series, the potential difference across 10 Ω is **twice** that of the 5 Ω one. (Bihar Police Constable 2026, Bihar Police Constable 2012)
- The equivalent resistance of resistors connected in parallel remains less than even the smallest among them; for this reason, connecting **four** 5 Ω resistors in parallel gives a **minimum** resistance of 5/4 = **1.25 Ω**, and three identical resistors of r in parallel give **r/3**. (NTPC 2017, NDA 2016, NDA 2010)
- If a 10 Ω wire is cut into two equal pieces (5-5 Ω) and connected in parallel, the equivalent resistance is **2.5 Ω**; cutting a wire of R into **6** equal parts and connecting them in parallel leaves **R/36** (each part R/6, six in parallel). (NTPC 2026)
- Connecting two out of three 2 Ω resistors in parallel and adding the third in series: 1 + 2 = **3 Ω**.
- **Fans, bulbs, tubelights in homes are connected in parallel**, so that everyone gets full voltage and others keep working if one is switched off.
- To run a **110 V bulb on 220 V**, a suitable resistor is connected in **series** with it, so that the extra 110 V drops across that resistor. (NDA 2008)
- If a 20 Ω lamp and a 4 Ω conductor are connected in series to a 6 V battery, the total resistance is 24 Ω, current is 0.25 A, voltage across the lamp is 5 V, and across the conductor is 1 V.

> **Solved Examples: Combination**
> - (1) 10 Ω, 20 Ω, 30 Ω in series, 12 V: R_s = 60 Ω; I = 12/60 = 0.2 A; potential difference 2 V, 4 V, 6 V (sum 12 V ✓).
> - (2) 6 Ω and 3 Ω in parallel, 12 V: R_p = (6 × 3)/(6 + 3) = 2 Ω; total I = 12/2 = 6 A; branches 12/6 = 2 A and 12/3 = 4 A (sum 6 A ✓).
> - (3) 110 V, 55 W bulb on 220 V mains: bulb's R = 110²/55 = 220 Ω, requires 0.5 A current. Total R = 220/0.5 = 440 Ω, so connect a **220 Ω** resistor in series.

> **Common confusion: Bulbs in series or parallel**
> - In identical bulbs, each bulb gets full voltage in **parallel**, hence more brightness; in **series**, voltage is divided and if one bulb breaks, all go out.
> - Adding more resistance in parallel **decreases the total resistance**, it does not increase it.

> **Trick: Two resistors in parallel**
> - Direct answer using **Product ÷ Sum**: 12 Ω and 4 Ω → 48/16 = **3 Ω**. If resistances are identical r, then **r ÷ number**.

## 10. Cells, Kirchhoff's laws and Wheatstone bridge

Series-parallel formulas are not enough for complex networks. Kirchhoff's two laws and the Wheatstone bridge appear in advanced exams.

- **Cells in series** (current leaves from the positive electrode of each cell): **ε_eq = ε₁ + ε₂ + …** and **r_eq = r₁ + r₂ + …**. If a cell is connected in reverse (negative terminals together), its ε is negative: ε_eq = ε₁ − ε₂.
- **Cells in parallel:** I = I₁ + I₂; **1/r_eq = 1/r₁ + 1/r₂** and **ε_eq/r_eq = ε₁/r₁ + ε₂/r₂** (sum of terms for n cells).
- **Kirchhoff's first (current / junction) law:** At any junction, the **sum of incoming currents = sum of outgoing currents**; it is based on **conservation of charge**. (Bihar Police SI 2021, Bihar Police Constable 2021, CHSL 2017)
- **Second (voltage / loop) law:** In any closed loop, the **algebraic sum** of electromotive forces and potential differences is zero; it is based on **conservation of energy**. Both laws relate to **electrical circuits**. (NDA 2019)
- Mark the current of every resistor with an arrow; if the current turns out positive at the end, the direction is as per the arrow, if negative, it is reversed. Bending wires or changing direction does not change the validity of the junction law.
- A **Wheatstone bridge** has four resistors; a battery is connected between two opposite points (**battery-arm**) and a **galvanometer** is connected between the other two (**galvanometer-arm**). When current in the galvanometer is zero, the bridge is **balanced** and **R₁/R₂ = R₃/R₄**; this finds an unknown resistance. A **meter bridge** is the experimental device for this principle.

> **Formulas for combination and bridge**
> - **Series (cells):** ε_eq = Σε, r_eq = Σr.
> - **Parallel (cells):** 1/r_eq = Σ(1/r_i); ε_eq/r_eq = Σ(ε_i/r_i).
> - **Balanced bridge:** R₁/R₂ = R₃/R₄ (I_g = 0); **unknown** R₄ = R₃R₂/R₁.

> **Solved Examples**
> - (1) Three 1.5 V cells in series: ε_eq = **4.5 V**. If each has r = 0.2 Ω, then r_eq = **0.6 Ω**.
> - (2) Two cells (2 V, 0.5 Ω) in series, external R = 4 Ω: ε = 4 V, r = 1 Ω; I = 4/(4 + 1) = 0.8 A; terminal-voltage = 0.8 × 4 = **3.2 V**.
> - (3) In a balanced bridge R₁ = 10 Ω, R₂ = 20 Ω, R₃ = 15 Ω: R₄ = R₃R₂/R₁ = 15 × 20/10 = **30 Ω**.
> - (4) Arms AB = 100 Ω, BC = 10 Ω, CD = 5 Ω, DA = 60 Ω, 15 Ω galvanometer in BD, 10 V on AC: galvanometer-current ≈ **4.87 mA** (unbalanced bridge, because 100/10 ≠ 60/5).

> **Remember: Kirchhoff and conservation**
> - **Junction law = conservation of charge; loop law = conservation of energy.** These are asked interchangeably.

> **Trick: Addition of errors**
> - When adding resistance in series, **errors add up**: (100 ± 3) + (200 ± 4) = **300 ± 7 Ω**. In R = V/I, **percentage errors add up**: if V has 5% and I has 2%, then R has **7%**.

## 11. Electric power, energy and Joule heating

The three forms of power, the value of kWh, and electricity bill calculation appear in almost every exam. Memorize the formulas in this section thoroughly.

| Quantity | Formula | SI Unit | Common Unit |
|---|---|---|---|
| Electric Power (P) | **P = VI = I²R = V²/R**; scalar, dimension [ML²T⁻³] | Watt (W) = J s⁻¹ = V A | kW, **megawatt (MW)**, horsepower: 1 hp = 746 W (Bihar Police SI 2024, Bihar Police Constable 2020, SSC JE 2018 +3) |
| Electric Energy (E) | **E = P × t** | Joule (J) | Watt-hour (Wh), **kilowatt-hour (kWh)** = 'unit' (NTPC 2026, Bihar Police Constable 2025, Bihar Police Constable 2021 +5) |
| Heat (Joule heating) | **H = I²Rt = VIt = V²t/R** | Joule | Calorie: 1 cal = 4.186 J |

> **Formulas for power and energy**
> - **P = VI**, **P = I²R**, **P = V²/R**: V in volts, I in amperes, R in ohms. (IR² is **not** an expression for power.)
> - **1 kWh = 1000 W × 3600 s = 3.6 × 10⁶ J**; 1 Wh = 3600 J; 1 unit = 1 kWh; 1 kW = 1000 W.
> - **Energy (kWh) = Power (kW) × time (h)**; **bill = units × rate (₹/unit)**.
> - **Joule's law:** H = I²Rt; H ∝ I² (R, t constant), H ∝ R (I, t constant), H ∝ t.

- **Power** is the rate of work (or energy conversion); **watt** is the power of an agent that does 1 J of work in 1 s. The unit is named after **James Watt** (1736–1819). **Megawatt** is a unit of power and is used to state electricity generation capacity. (Bihar Police SI 2024, Bihar Police Constable 2020, CGL 2014 +1)
- **kWh is a unit of energy**, not power, and is the **practical (commercial) unit** of electrical energy; the electricity bill is based on this (unit). If 1 kW of power runs for 1 hour, 1 kWh is consumed. (NTPC 2026, Bihar Police Constable 2025, Bihar Police Constable 2021 +6)
- **Joule heating:** Source energy becomes heat due to current in a resistor; this is how heaters and irons work. High current can make a wire so hot that it starts glowing (fuse wire uses this).
- Electrons in a conductor give energy to ions during collisions, so atoms vibrate more and the conductor heats up; power loss **P = I²R_c = P²R_c/V²**, which is why transmission is done at **high voltage**.
- We pay for **energy, not electrons**; electrons are not consumed in the circuit. An average Indian urban family consumes ~200 J s⁻¹.

| Comparison | Result |
|---|---|
| Lower wattage bulb at same voltage | **Dim** light, **higher resistance** (R = V²/P) (Bihar Police Constable 2017, UPPSC 2013, UPPSC 2009 +1) |
| 200 W vs 400 W (same voltage) | R of 200 W is **twice** the R of 400 W (Bihar Police SI 2020) |
| 60 W vs 150 W (same voltage) | Resistance of 60 W bulb is **higher** (Bihar Police Constable 2017) |
| Both V and I doubled | P is **four times** (CGPSC 2016) |
| R constant, V halved | P is **one-fourth** (Bihar Police SI 2021) |
| Consumption for light (increasing order) | **LED < CFL < fluorescent tube < incandescent bulb**; LED consumes the least energy (NDA 2012) |
| Consumption in increasing order | Fan < Television < Electric press < Electric kettle (UPPSC 1992) |

> **Solved Examples: Power and electricity bill**
> - (1) 60 W bulb at 240 V: I = P/V = 60/240 = **0.25 A**.
> - (2) Resistance of 220 V, 1000 W heater R = V²/P = 220²/1000 = 48400/1000 = **48.4 Ω**; current I = 1000/220 ≈ **4.55 A**.
> - (3) Heat in 2 A, 50 Ω wire in 2 minutes H = I²Rt = 4 × 50 × 120 = **24000 J**.
> - (4) 2 kWh = 2 × 3.6 × 10⁶ = **7.2 × 10⁶ J**.
> - (5) **Bill:** Suppose 2 fans (75 W, 8 h), 5 bulbs (40 W, 5 h), TV (100 W, 4 h), geyser (2000 W, 0.5 h) run daily. Energy in Wh: 2 × 75 × 8 = 1200; 5 × 40 × 5 = 1000; 100 × 4 = 400; 2000 × 0.5 = 1000; total = 3600 Wh = **3.6 kWh/day**. In 30 days 3.6 × 30 = **108 units**. Assuming rate ₹6.50 per unit, bill = 108 × 6.5 = **₹702**.
> - (6) 400 W refrigerator 8 hours daily: 0.4 kW × 8 = 3.2 kWh/day; in 30 days **96 kWh**; at ₹3 per unit **₹288**.

> **Common confusion: Power vs Energy**
> - **kWh is a unit of energy, not power**; **kW is a unit of power**. A 'unit' means **1 kWh**.
> - **Lower wattage = higher resistance** (at the same voltage). However, when connected in **series**, the bulb with higher R glows brighter (P = I²R, current is the same).

> **Trick: Electricity bill**
> - **kWh = Watts × hours ÷ 1000.** First, add the Wh of all appliances, then divide by 1000, multiply by 30 days, and finally by the rate.
> - **P ∝ V²** (R is constant): If voltage is halved, power becomes one-fourth; if voltage is doubled, power becomes four times.

## 12. AC power and transmission

Basics of power factor and transformers to understand household AC and long-distance transmission.

- In an AC circuit, average power **P = VI cosφ**; **cosφ** is called the **power factor**, where φ is the phase angle between voltage and current.
- In a **pure resistor**, φ = 0, cosφ = 1, and power dissipation is maximum; in a **pure inductor or capacitor**, φ = 90°, cosφ = 0, so current flows but there is no power dissipation. Such current is called **wattless**. At **resonance** also, cosφ = 1.
- At a **low power factor**, more current is required to deliver the same power, and **I²R loss** increases during transmission; the power factor is brought close to 1 by connecting an appropriate capacitor in parallel. The power used is never negative.
- **Transmission:** Loss in wire P_c = P²R_c/V², meaning loss decreases by the square of the voltage increase. Therefore, generator voltage is increased using a **step-up transformer** for transmission and decreased at sub-stations and poles using a **step-down transformer**.

> **Transformers and AC power**
> - **V_s/V_p = N_s/N_p**; in an ideal case, **I_pV_p = I_sV_s**. Step-up: N_s > N_p, voltage ↑, current ↓; step-down: vice versa.
> - **P = VI cosφ**; in a resistor, cosφ = 1.

> **Solved examples**
> - (1) 220 V, 2 A current and cosφ = 0.5: P = 220 × 2 × 0.5 = **220 W**.
> - (2) Transformer N_p = 100, N_s = 500, V_p = 220 V: V_s = 220 × 500/100 = **1100 V**. If input current is 5 A (power 1100 W), then I_s = 1100/1100 = **1 A**.
> - (3) Increasing transmission voltage by 10 times reduces wire loss to **1/100** due to P²R_c/V² while sending the same power.

- Causes of energy loss in a transformer: **flux leakage, resistance of windings** (reduced by using thick wire in the high-current coil), and **eddy currents** (reduced by using a laminated core). A step-up transformer **does not violate the law of conservation of energy**; if voltage increases, current decreases in the same proportion. (Some sources state that **240 V** reaches homes.)

## 13. Domestic circuit and wire colour code

The entire household electrical structure is based on parallel connection. Three wires, their colors, and pin configurations are in the table below.

- Electricity in homes comes from the **mains**, reaching via poles or underground cables. In India, homes are supplied with **220 V and 50 Hz AC**; there is a potential difference of 220 V between the two supply wires, live and neutral. (Bihar Police Constable 2021, NDA 2012)
- Wires go to the **main fuse → electricity meter → main switch → distribution box**; the box has a separate fuse for each circuit. Usually, there are two circuits: **15 A** (for high-power appliances like geysers, coolers) and **5 A** (for bulbs, fans, etc.).
- **Fans, bulbs, tubes, and all appliances are connected in parallel**; domestic wiring is essentially a parallel connection so that every appliance gets the full supply voltage and operates **independently**. Every appliance has its own on/off switch. (NTPC 2026, Bihar Police SI 2026, Bihar Police Constable 2023 +3)
- Wires are generally covered with an insulating layer of **PVC** (polyvinyl chloride).
- Multiple appliances can be connected to a single wall socket using a **power strip**, but connecting too many or faulty appliances carries the risk of overloading. (CHSL 2018)
- **Suspension-type** insulators are used for high-voltage transmission lines. (Steno 2017)

| Wire | Insulation color (as per standard text) | Role | Connection |
|---|---|---|---|
| Live (phase) | **Red** | Positive wire; fuse is in series with this | From power station to appliance (NDA 2018, MTS 2016) |
| Neutral | **Black** | Negative wire; in domestic supply, the black-insulated wire is neutral | Returns the current (NDA 2018, CGPSC 2014) |
| Earth | **Green** | For safety; the green-insulated wire is usually the earth wire, not live | Metal plate buried in the ground (NDA 2018, SSC JE 2018) |

| Plug pin | Connection |
|---|---|
| **Longest (thickest) pin** of a three-pin plug | **Earth wire** (UPPSC 2007) |
| Earth wire of the cable | To the **outer metallic body** of the appliance (SSC Matric 2006) |

> **Common confusion: Wire colors**
> - **Standard answer:** Live **red**, neutral **black**, earth **green**. In the Bureau of Indian Standards (BIS), the phases of three-phase supply are **red, yellow, blue**, neutral is **black**, and the safety earth wire is **green-yellow**; in some foreign systems, live is **brown** and neutral is **blue**.
> - **Voltage:** Standard answer **220 V** (50 Hz); in some exams, **230 V** or **240 V** (the declared low voltage in Indian standards is 240 V, and the change to 230 V is currently deferred).
> - The **green** wire is for **earthing**, **not live** — this trap has been asked many times.

> **Remember**
> - The appliance is connected between live and neutral wires; the **fuse** is placed in the **live wire**, and the **earth wire** connects to the **metal body of the appliance**.

## 14. Fuse, short circuit, overloading and earthing

Four major terms in domestic safety: fuse, MCB, earthing, and short circuit. Exams ask about their causes, properties, and differences.

- **Short circuit**: If insulation fails or there is a fault in the appliance, and the **live and neutral wires directly touch each other**, the current in the circuit increases **suddenly and significantly**. **Overloading** occurs when too many appliances are connected to a single socket or the supply voltage increases suddenly. (Bihar Police SI 2023, CAPF 2022, Bihar Police SI 2019 +1)
- A **fuse** works on the **heating effect of current (Joule heating)** and is connected in **series with the live wire** in the circuit. If excessive current flows, it **melts**, breaks the circuit, and protects appliances from damage and fire. The **fuse** is the most important measure for protection against both **overloading and short circuiting**. (Bihar Police Constable 2024, NDA 2016, MTS 2016 +8)
- A **fuse wire** is made of an **alloy** with a **low melting point** and **high resistance**; usually **tin-lead**. The most suitable characteristic: **low melting point** (and it must be a conductor). Copper, silver, etc., are also used in high-current fuses. (Bihar Police Constable 2021, Bihar Police Constable 2020, NDA 2019 +7)
- The **rating** of a fuse is given in **amperes (current)**: for example, a fuse with a rating of **16 A** melts and breaks the circuit if the current exceeds 16 A. Domestic fuses are usually 1, 2, 3, 5, 10 A, etc., and a rating slightly higher than the appliance's current is chosen. (CGL 2020, NDA 2012)
- An **MCB** (miniature circuit breaker) cuts off the supply during a **short circuit** and works on the **magnetic effect of current**. (Bihar Police SI 2016, Bihar Police Constable 2016)
- A **surge protector** protects appliances from sudden increases (spikes) in voltage. (NTPC 2017)
- In **earthing**, the metal body of an appliance is connected to the ground via a low-resistance path so that even if the live wire touches the body, the potential of the body remains equal to the ground, preventing **electric shocks**. The process of sending the charge of a **charged object into the earth** is also earthing. The human body is a good conductor, so an accident is inevitable without an earth wire. (CHSL 2018, NDA 2008, UPPSC 2002)
- **Do not pour water on fire:** Pouring water on an electrical fire can cause a fatal electric shock (**electrocution**). Do not perform fuse and repair work yourself, and do not connect too many appliances to one socket to avoid overloading. (CHSL 2018, SSC Matric 2008)

| Safety device | Working principle | Protection against |
|---|---|---|
| Fuse | Heating effect of current; wire melts | Overloading, short circuit (Bihar Police Constable 2024) |
| MCB | Magnetic effect of current | Short circuit (Bihar Police SI 2016, Bihar Police Constable 2016) |
| Earthing | Metal body connected to ground | Electric shock (UPPSC 2002) |
| Surge protector | Preventing voltage spikes | Sudden increase in voltage (NTPC 2017) |

> **Solved examples: Choosing a fuse**
> - (1) 1 kW iron at 220 V: I = 1000/220 ≈ 4.55 A, so a **5 A** fuse is appropriate.
> - (2) 2 kW geyser at 220 V: I = 2000/220 ≈ 9.09 A; a 10 A fuse/circuit is required, so it is operated on a **15 A** circuit.
> - (3) Maximum total power for a 5 A circuit at 220 V = VI = 220 × 5 = **1100 W**; if a load greater than this is applied, the fuse will melt.

> **Common confusion: Property of fuse wire**
> - The **main property is low melting point** (and relatively high resistance). 'High melting point' is a trap.
> - **Fuse ≠ MCB:** A fuse works on the heating effect and must be replaced once it melts; **MCB works on the magnetic effect**.
> - Current increases in **both short-circuiting and overloading**, but in short-circuiting, the current increases **very rapidly to a very high value**.

> **Trick: Wires and colours**
> - **Red = Live (danger), Black = Neutral, Green = Earth (safety)**; the fuse is always in the red wire, and the earth pin is the longest.
