# 4.2 Electronics: Semiconductors, Diodes, Transistors and Logic Gates

> This is a **master note**: A comprehensive compilation of the essence of all **NCERT Class 6 to 12** textbooks on this topic and facts asked in **previous competitive exams** (from 10th-level to graduation-level — Constable, Sub-Inspector, SSC, Railways, BPSC, UPSC). Where sources differ, **NCERT** is considered the standard.

This topic explains how substances like silicon behave with electricity and how diodes, transistors, LEDs, solar cells, and logic gates are made from them. Direct questions like "which is a semiconductor", "use of a diode", "who discovered the transistor", and "truth table of a gate" appear repeatedly in exams. Everything here is linked in a story-like sequence from simple to difficult.

## 1. Classification of solids by conductivity

The entire edifice of electronics stands on the fact that some materials are neither complete conductors nor complete insulators. First, let us make this distinction clear.

| Category | Resistivity ρ (Ω m) | Conductivity σ (S m⁻¹) |
|---|---|---|
| Metal (conductor) | 10⁻² to 10⁻⁸ (very low) | 10² to 10⁸ (very high) |
| Semiconductor | 10⁻⁵ to 10⁶ (intermediate) | 10⁵ to 10⁻⁶ |
| Insulator | 10¹¹ to 10¹⁹ (very high) | 10⁻¹¹ to 10⁻¹⁹ (very low) |

- These values are only **orders of magnitude**; the boundaries are not rigid. Metals, semiconductors, and insulators are not distinguished solely by looking at resistivity; band structure is also examined. The resistivity of a semiconductor lies between that of a metal and an insulator.
- **The effect of temperature is opposite:** The resistance of a metal increases with temperature, but that of a semiconductor **decreases**, meaning its temperature coefficient of resistance is **negative**, and conductivity increases upon heating. The reason is that the number of free carriers increases with temperature to such an extent that the effect of decreasing relaxation time is suppressed. Heating pure silicon will decrease its resistance. (Bihar Police SI 2022, BPSC 2020, UPPSC 2017 +2)
- **The effect of impurity:** Adding a small amount of a suitable impurity significantly reduces the resistivity of a semiconductor. The semiconductors used in electronic devices are made by taking advantage of this.
- Solids that conduct electricity at high temperatures but not at low temperatures are called **semiconductors**. At absolute zero (0 K), the conductivity of a pure semiconductor is zero and its resistance is infinite, meaning it behaves like an insulator. Even a non-metal like selenium has semiconductor nature rather than being a poor conductor. (CGL 2013, UPSC 2007, RPSC 1992)

> **Remember**
> - Semiconductor = **intermediate** resistivity + resistance **decreases** with increasing temperature + conductivity **increases** with impurity. All three points appear in exams in various forms.

## 2. Energy bands

Resistivity is the result; the cause is hidden in the band structure. This section explains why Si is a semiconductor and diamond is an insulator.

- In an isolated atom, the energy of an electron is determined by its orbit. In a crystal, atoms are so close that outer orbits overlap and the environment of each electron is different, so energies spread out into almost continuous bands (**bands**). The band in which valence electrons reside is the **valence band** and the one above it is the **conduction band**.
- The gap between the two is the **energy gap** E_g. At 0 K, the valence band is completely filled and the conduction band is completely empty.
- A crystal of N atoms of Si or Ge has a total of **4N** valence electrons and **8N** available states. As the interatomic distance is reduced, these first split into two bands, then overlap, and finally split into two bands again leaving E_g; then each band has 4N states, meaning the lower band is just filled and the upper one remains empty.

| Material | Band Position | E_g | Result |
|---|---|---|---|
| Metal (conductor) | Conduction band partially filled or overlaps with valence band | ≈ 0 | Electrons move easily; low resistance (CGL 2014) |
| Insulator | Large gap in between; conduction band empty | > 3 eV | Even thermal excitation cannot promote electrons; no conduction |
| Semiconductor | Small but finite gap | < 3 eV (0.2 to 3 eV) | At room temperature, some electrons jump across; medium resistance |

| Element (Group 14) | E_g (eV) | Lattice Constant (Å) | Behavior |
|---|---|---|---|
| Carbon (diamond) | 5.4 | 3.56 | Insulator |
| Silicon (Si) | 1.1 | 5.43 | Semiconductor |
| Germanium (Ge) | 0.7 | 5.66 | Semiconductor |
| Tin (Sn) | 0 | — | Metal |

- The lattice structure of all three (C, Si, Ge) is identical to **diamond** and each atom is surrounded by four neighbors. Yet their four bonded electrons are in the second, third, and fourth orbits respectively, so the energy required to remove an electron is lowest in Ge and highest in carbon. Result: significant numbers of free electrons are formed in Si and Ge, and negligible in diamond.

> **Avoid Confusion**
> - **Tin is also a Group 14 element, but it is a metal** (E_g = 0). Assuming "same group = same behavior" is a trap. Similarly, the larger the E_g, the greater the insulator: C (5.4) > Si (1.1) > Ge (0.7).

> **Trick**
> - To remember the order of E_g: **C > Si > Ge > Sn**, meaning the lower (heavier) the element, the smaller the gap. Dividing line: above 3 eV is insulator, below is semiconductor.

## 3. Semiconducting materials

The most favorite question in exams: "Which of the following is a semiconductor?" Therefore, solidify both examples and exceptions.

| Category | Examples | Remark |
|---|---|---|
| Elemental | Silicon (Si), Germanium (Ge), Selenium | Most commonly used Si and Ge (UPPSC 2018, SSC JE 2018, NTPC 2017 +3) |
| Inorganic compounds | GaAs, CdS, CdSe, InP, InSb, AlP, ZnS, HgTe | Compounds of groups 13-15 and 12-16 (CDS 2017) |
| Organic | Anthracene, doped phthalocyanine | Devices made after 1990 |
| Organic polymers | polypyrrole, polyaniline, polythiophene | future of polymer/molecular electronics |

- **Silicon** is the commonly used semiconductor at room temperature; **germanium** is too. Computer **IC chips** are made of **silicon**, and silicon-germanium is widely used in the semiconductor chip and transistor industry. Germanium is an important semiconductor material for transistors. (UPPSC 2018, SSC JE 2018, NTPC 2017 +8)
- **What are not semiconductors:** Krypton (inert gas) and **quartz** are not semiconductors, whereas Si, Ge, Se, and gallium arsenide (GaAs) are. These are the usual options in "which is not a semiconductor" questions. (CDS 2017, Steno 2017)
- The average valence of 13-15 compounds like **GaAs** is 4, similar to Si and Ge; GaAs has a faster response and revolutionized device manufacturing. Bonds in 12-16 compounds are not completely covalent.
- **Transition-metal oxides** behave differently: TiO, CrO₂, ReO₃ are metallic (ReO₃ resembles copper), while the properties of VO, VO₂, etc., depend on temperature.
- **Purification:** Ultra-pure semiconductors like Ge and Si are produced by **zone refining**: when a moving heater ring is passed over the rod, impurities collect at one end, which is then cut off.

> **Interesting Uses of Semiconductors**
> - **Thermistors** (temperature-sensitive resistors) are used in electronic thermometers.
> - **Liquid crystals** are used in wristwatches, calculators, and display boards (LCDs); TV and computer CRTs are now being replaced by LCDs.
> - **Nano-structure:** A structure formed by reducing just one dimension of a material down to the nanoscale is called a **quantum well**. Nanoparticles of some metallic oxides are used in cosmetics, and some nanoparticles entering the environment are unsafe for humans.

> **Avoid Confusion**
> - Selenium is a non-metal, but assuming "it is a non-metal, so it is an insulator" is incorrect; it has semiconductor nature. Similarly, both germanium and silicon are used in chips, but **solar cells mainly use silicon**.

## 4. Intrinsic semiconductors

There are two carriers of conduction in pure Si or Ge: electrons and holes. Once you understand the concept of a hole, everything else becomes easy.

- **Covalent bond**: Each atom shares one of its 4 valence electrons with each of its four neighbors. The shared electron pair constitutes the bond. At very low temperatures, all bonds remain intact.
- As the temperature rises, thermal energy breaks a bond: an electron becomes **free** and leaves behind a vacancy with an effective charge of **+q**. This is called a **hole**; it moves like a virtual free particle with a positive charge.
- In an intrinsic semiconductor, **n_e = n_h = n_i** (n_i = intrinsic carrier concentration) and the total current **I = I_e + I_h**. Electron current is constituted by carriers moving toward the positive potential and hole current by those moving toward the negative potential.
- How a hole moves: An electron from a neighboring bond jumps into the vacancy, causing the hole to shift in the opposite direction. The real motion is of bound electrons, while the motion of the hole is a convenient way to explain it.
- Along with carrier generation, **recombination** also takes place (electrons and holes collide and annihilate each other). In equilibrium, rate of generation = rate of recombination.
- **At 0 K**, the conduction band is empty in the band diagram, so an intrinsic semiconductor behaves like an insulator. **At T > 0 K**, thermal excitation sends electrons into the conduction band and creates an equal number of holes in the valence band. This is why conductivity increases with temperature. (RPSC 1992)
- At room temperature, the conductivity of an intrinsic semiconductor is so low that it cannot form a useful device. Therefore, conductivity is increased by **adding impurities** (next section). Note that thermal activation, optical activation, and impact ionization create electron-hole pairs, but impurity injection (doping) **does not** create pairs. (MPPSC 2022)

> **Solved Example: Bands and Carriers**
> - In a pure Si crystal at room temperature, n_i = 1.5×10¹⁶ m⁻³, so n_e = n_h = 1.5×10¹⁶ m⁻³ and total free carriers per cubic meter = 2 × 1.5×10¹⁶ = **3.0×10¹⁶**. At 0 K, both will be zero and the material will behave like an insulator.

> **Avoid Confusion**
> - **A hole is not a real particle**, it is a vacancy of an electron; and the freed electron does not participate in the motion of the hole. In an intrinsic semiconductor, both carriers are present in **equal** numbers; inequality arises only from impurities.

## 5. Extrinsic semiconductors, doping

Doping is the art by which a useless pure semiconductor becomes a useful device. Master the pair of donor-acceptor and majority-minority carriers.

- The process of adding suitable impurities to a semiconductor is called **doping**. Impurity concentration on the order of ppm (parts per million) increases conductivity manifold. The impurity atom should be of approximately the same size as the host so that the lattice is not distorted. Such materials are called **extrinsic semiconductors**.
- **n-type:** **Pentavalent** (Group 15) impurities (**As, Sb, P**) are added to tetravalent Si/Ge. Four electrons form bonds, while the fifth becomes loose and free. Such an impurity is a **donor**. Adding arsenic to germanium produces an n-type semiconductor. (CGL 2016, CGL 2013)
- **p-type:** **Trivalent** (Group 13) impurities (**B, Al, In, Ga**) are added. The fourth bond remains incomplete, meaning a hole is formed. Such an impurity is an **acceptor**. Doping pure Si with aluminum makes it p-type; adding boron, a trivalent group 13 element, also produces p-type. (Bihar Police Constable 2020, CDS 2017, CGL 2016)
- In p-type semiconductors, **majority carriers are holes** and electrons are minority; acceptor atoms themselves become negative ions after supplying holes. (NDA 2017)
- The number of electrons supplied by donors depends mainly on doping, not on temperature; thermal carriers increase with temperature.
- **Aluminum is an acceptor**, not a donor; **phosphorus, arsenic, and antimony are donor** atoms. (CGL 2016)

| Comparison | n-type | p-type |
|---|---|---|
| Valency of impurity | 5 (Group 15) | 3 (Group 13) |
| Name of impurity | Donor (As, Sb, P) | Acceptor (B, Al, In, Ga) (CGL 2016) |
| Majority carriers | Electrons | Holes (NDA 2017) |
| Minority carriers | Holes | Electrons |
| Energy level | E_D, slightly below E_C | E_A, slightly above E_V |
| Comparison of carriers | n_e ≫ n_h | n_h ≫ n_e |

- In all extrinsic and intrinsic semiconductors at thermal equilibrium, **n_e · n_h = n_i²**. Still, the material remains completely **neutral**, because the charge of excess carriers is equal and opposite to the charge of ionized cores.
- Increasing majority carriers decreases minority carriers (they get more opportunities to meet and recombine).
- The donor level E_D is **slightly below** the bottom of the conduction band, and the acceptor level E_A is **slightly above** the top of the valence band, so at room temperature most donors and acceptors are ionized.
- Releasing the fifth electron of a donor requires ≈ 0.01 eV in Ge and ≈ 0.05 eV in Si, whereas lifting an electron from an intrinsic semiconductor requires ≈ 0.72 eV in Ge and ≈ 1.1 eV in Si. This is why doping is so effective.

> **Solved Example: n_e · n_h = n_i²**
> - In an n-type Si, n_e = 3×10²² m⁻³ and intrinsic concentration n_i = 1.5×10¹⁶ m⁻³. Holes: n_h = n_i²/n_e = (1.5×10¹⁶)² ÷ (3×10²²) = 2.25×10³² ÷ 3×10²² = **7.5×10⁹ m⁻³**. Electrons are about 4×10¹² times more than holes, so they are the majority.

> **Trick**
> - **"Five = Donor = n (negative), Three = Acceptor = p (positive hole)"**. And do not be confused by the name: n-type is not negatively charged itself, it is **neutral**; "n" only points to the carrier (negative electron).

> **Avoid Confusion**
> - **Doping does not create electron-hole pairs**: they are created by thermal/optical activation and impact ionization. Doping only increases the number of one type of carrier. Also, options like "Aluminum is a donor" are incorrect.

## 6. The p-n junction

The heart of every diode, transistor, and solar cell is the p-n junction. This section explains what happens right there when the junction is formed.

- If a pentavalent impurity is added to one part of a p-Si wafer to make it n-Si, a **metallurgical junction** is formed between the two. Two processes occur when this junction is formed: **diffusion** and **drift**.
- **Diffusion**: Due to the concentration gradient, holes spread from p→n and electrons from n→p; this causes diffusion current to flow. **Drift**: The electric field created at the junction pushes the carriers in the opposite direction; this drift current is opposite to the diffusion current.
- Upon the departure of electrons, **immobile positive ions** (donors) are left on the n-side and **immobile negative ions** (acceptors) on the p-side. This double layer of charge is called the **depletion region**, because free carriers have left this area. The thickness is about 0.1 µm.
- Initially, diffusion current is high and drift current is low; as the field increases, drift increases, and when both become **equal**, equilibrium is established. **Net current at the junction is zero in equilibrium**.
- The p-material becomes negative relative to the n-material and a potential difference is set up across it, which opposes further flow of carriers. This is called the **barrier potential**.

> **Avoid Confusion**
> - **A p-n junction is not formed by joining two plates.** Surfaces are much rougher than atomic distances (~2–3 Å), so continuous contact at the atomic level is not established. The junction has to be created within the crystal itself by doping.

> **Remember**
> - A potential barrier is formed at the junction, but there is no external source: in equilibrium **diffusion = drift** and current is zero. External voltage (bias) decreases or increases this barrier.

## 7. Junction diode and its V-I characteristics

Diode = p-n junction + two terminals. Its habit of flowing in only one direction is the root of all subsequent applications.

- A semiconductor **diode** is basically a p-n junction with metallic contacts, a two-terminal device. Current flows in it in only **one direction**; reversing the battery polarity makes the current almost zero. (NDA 2014)

| Comparison | Forward bias | Reverse bias |
|---|---|---|
| Battery connection | Positive terminal → p, Negative terminal → n | Positive terminal → **p**, Negative terminal → **n** |
| Effective barrier | V₀ − V (decreases) | V₀ + V (increases) |
| Depletion region | Narrow | Wide (increases) |
| Current | mA order (minority injection) | µA order (drift; reverse saturation current) |
| Resistance | Low | Very high |

- **Threshold (cut-in) voltage:** In forward bias, current remains negligible up to a certain voltage, then increases exponentially. It is ≈ **0.2 V** in germanium diodes and ≈ **0.7 V** in silicon diodes.
- In **reverse bias**, the reverse saturation current (~µA) remains nearly constant; it suddenly increases sharply at the **breakdown voltage V_br**. If the current exceeds the manufacturer's limit, the diode overheats and gets destroyed (even in forward bias). Ordinary diodes are not operated in the breakdown region.
- The V-I characteristic curve of a diode is **non-linear**, so it **does not obey Ohm's law**: reversing the direction of voltage does not yield a current of the same magnitude. It acts as a rectifier precisely because of this asymmetry.
- **Dynamic resistance** r_d = ΔV/ΔI.

> **Key formulas for diodes**
> - Effective barrier in forward bias = V₀ − V; in reverse bias = V₀ + V (V₀ = built-in potential, V = external voltage).
> - Dynamic resistance r_d = ΔV/ΔI (inverse of the slope at any point on the V-I curve).

> **Solved example: Dynamic resistance**
> - When the forward voltage across a Si diode is increased from 0.70 V to 0.75 V, the current increases from 10 mA to 30 mA. ΔV = 0.05 V, ΔI = 20 mA = 0.02 A, hence r_d = 0.05/0.02 = **2.5 Ω**.

> **Avoid common confusion**
> - In reverse bias, **the width of the depletion layer increases**, not decreases (it decreases in forward bias). Also, the reverse current is not zero, it is of the **µA order**, which is almost independent of voltage. The threshold for silicon is ≈ 0.7 V and for germanium is ≈ 0.2 V; do not memorize them the other way around.

## 8. Rectifiers

The question on the most common application of diodes appears in almost every exam: converting alternating current into direct current.

- **Diodes are used in rectification**, meaning conversion of alternating current (AC) to direct current (DC). The device that performs this task is called a **rectifier**. (UPSSSC 2021, Steno 2017, CGL 2016 +7)
- **Half-wave rectifier:** A single diode, secondary winding, and load R_L in series. Current is obtained only during the half-cycle in which the diode is forward-biased; in the other half-cycle, it is blocked due to reverse bias. The output is pulsating, but **unidirectional**.
- **Full-wave rectifier:** Two diodes (n-sides connected) and a center-tapped transformer. D₁ conducts in one half-cycle and D₂ in the other, so output is obtained in both half-cycles; this is more efficient than the half-wave rectifier. Each diode receives only half of the total secondary voltage. If a center tap is not available, a four-diode bridge circuit is used.
- **Filter:** A **capacitor** (or an inductor in series) is connected in parallel with the load to make the output steady. The capacitor charges up to the peak value and discharges slowly until the next half-cycle; the larger the time constant R_L·C, the closer the output is to the peak value. This is standard in power supplies. The breakdown voltage of the diode in a rectifier must be kept significantly higher than the peak voltage.

| Comparison | Half-wave | Full-wave |
|---|---|---|
| Number of diodes | 1 | 2 (center-tapped) or 4 (bridge) |
| Output obtained | In only one half-cycle | In both half-cycles |
| Transformer | Ordinary | Center-tapped (in two-diode type) |
| Efficiency | Low | High |

> **Solved example: Which diode operates in full-wave rectification**
> - In a center-tapped circuit, when terminal A is positive, B is negative (out of phase). Diode D₁ connected to A becomes forward-biased and conducts, while D₂ remains off in reverse bias. During the next half-cycle when B becomes positive, **D₂ will conduct** and D₁ will be off; in both cases, the current flows through the load in the same direction.

> **Remember**
> - **Rectifier = Diode**; Capacitor = Filter. Not both LC or RC, "the larger the R_L·C, the smaller the ripples". Also, Zener diode is not a rectifier, it is a **voltage regulator**.

## 9. Zener and special diodes

Ordinary diodes are protected from breakdown; Zener diodes are specifically designed to operate in that breakdown region.

- **Zener diode** (named after inventor C. Zener): A diode designed to operate in reverse bias in the breakdown region. Both its p and n regions are **heavily doped**, so the depletion region is very thin (< 10⁻⁶ m) and even at a small reverse bias, the electric field is very strong (~5×10⁶ V/m).
- When the reverse voltage equals V_z, the field pulls valence electrons out of the host atoms (**field ionization**, required field ~10⁶ V/m), causing the current to increase sharply. Beyond that, no matter how much the current changes, the Zener voltage remains approximately **constant**.
- **Application:** A Zener diode acts as a **voltage regulator**, meaning it provides a constant voltage (regulated) power supply. Unregulated dc in the circuit passes through a series resistor R_s and is applied across the reverse-biased Zener. Whether the input decreases or increases, the difference drops across R_s and the voltage across the Zener remains constant. The Zener current is kept significantly higher (about 5 times) than the load current. (Bihar Police Constable 2020, CGL 2002)
- **Schottky diodes** are used in electronic circuits requiring extremely high-speed switching. (MPPSC 2022)

> **Solved example: R_s in a Zener regulator**
> - A Zener with V_z = 5.0 V, load current 5 mA, and unregulated input 10 V. Zener current = 5 × 5 = 25 mA, so total current through R_s = 25 + 5 = 30 mA. Voltage drop across R_s = 10 − 5 = 5 V. R_s = 5 / 0.030 ≈ **167 Ω** (in practice, the nearest standard value of 150 Ω is taken).

> **Avoid common confusion**
> - An ordinary diode can be **destroyed** by breakdown, but a Zener diode is built specifically for breakdown (provided the current is within the specified limit). Rectification → Diode; **Regulated (stable) voltage → Zener**; do not mix these two up.

## 10. Optoelectronic devices

p-n junction devices that convert light into electricity and electricity into light. LEDs and solar cells are most frequently asked in exams.

| Device | Bias | Conversion / Operation | Application |
|---|---|---|---|
| Photodiode | Reverse | Light-intensity → change in reverse current | Optical detector |
| LED | Forward | Electrical energy → Light energy | Indicators, lights, remotes, communication (CDS 2013) |
| Solar cell | None | Light (solar) energy → Electrical energy | Satellites, calculators, panels (NDA 2022, UPPSC 2022, CPO 2017 +1) |

- **Photodiode:** A diode with a transparent window. When photons with energy greater than E_g (hν > E_g) fall on it, electron-hole pairs are generated near the depletion region; the electric field of the junction separates them and produces an emf. The photo-current is **directly proportional** to the intensity of light.
- **Why reverse bias only:** The additional carriers generated by light are equal in number, but the fractional increase in minority carriers is very large. Therefore, the effect of light on reverse current is much easier to measure compared to forward current.
- **LED** (Light Emitting Diode) is a diode that emits light when current flows through it. It operates on the principle of **electroluminescence** and converts electrical energy into light energy. (JPSC 2021, NDA 2018, CDS 2013)
- **Operation:** Heavily doped p-n junction under forward bias. Minority carriers near the junction **recombine** with majority carriers and release energy in the form of photons; photon energy ≈ E_g. Light emerges through a transparent cover.
- **LED Materials:** For visible LEDs, E_g must be at least 1.8 eV. Various colors are produced using GaAs₁₋ₓPₓ: GaAs₀.₆P₀.₄ (E_g ≈ 1.9 eV) **red**, GaAs (E_g ≈ 1.4 eV) **infrared**.
- **Characteristics:** V-I curve is similar to a Si diode but with a higher threshold voltage that varies with color; reverse breakdown voltage ≈ **5 V** (low), hence protected from high reverse voltages. As forward current increases, intensity first increases to a maximum and then decreases.
- **Advantages of LED:** Low voltage and power, no warm-up time, fast on-off, long life, durability, and nearly monochromatic light. The energy consumption of an LED bulb is **lower** than that of tungsten filament, neon, and CFL bulbs; hence LED lamps are promoted nationwide and modern TV screens are made with LEDs. (Bihar Police Constable 2020)
- **In daily life:** Connect the long wire of the LED lamp to the positive terminal of the battery and the short one to the negative terminal. It glows even at a weak current and its use is increasing in traffic signals. CFL contains mercury, so broken CFLs should be disposed of safely.
- **Discovery:** Visible light LED was invented by **Nick Holonyak**.

- **Solar cell** (photovoltaic cell) converts solar energy into electrical energy. It works on the photovoltaic effect (like a photodiode, but without external bias and with a large area junction). Solar cells are made of semiconductor materials, and **silicon** is mainly used. (Bihar Police SI 2023, NTPC 2022, NDA 2022 +7)
- **Structure:** About 300 µm of p-Si wafer, on top of it ~0.3 µm of thin n-Si layer, metal contact at the back and metal grid on top (less than 15% of the area) so that light can reach.
- **Three stages of emf:** Generation (e-h pairs from hν > E_g), separation (electrons towards n, holes towards p), and collection (at front and back contacts). Consequently, the p-face becomes positive and the n-face becomes negative.
- The **I-V curve lies in the fourth quadrant**, because the solar cell does not take current, it gives current.
- **Selection of material:** Ideal E_g ≈ 1.5 eV. Si (1.1), GaAs (1.43), CdTe (1.45), CuInSe₂ (1.04 eV). Criteria: E_g (1.0–1.8 eV), light absorption (~10⁴ cm⁻¹), conductivity, raw material availability, and cost. Bright sunlight is not mandatory, any light with energy greater than E_g will work.
- If you choose **CdS, CdSe (E_g ≈ 2.4 eV)**, only the upper part of the spectrum will be utilized; if you choose **PbS (≈ 0.4 eV)**, the light will be absorbed right in the top layer and will not reach the junction region. GaAs is better than Si due to its higher absorption coefficient.
- **Practical aspect:** A single cell gives 0.5–1.0 V and about 0.7 W in sunlight; panels are made by combining multiple cells. Advantages: No moving parts, low maintenance, works without focus, installation in remote locations. Disadvantages: Limited special-grade silicon, expensive manufacturing, silver used in connecting panels, and low efficiency. Uses: Satellites, spacecraft like Mars orbiter, remote TV relays, traffic signals, calculators, and toys.

> **Trick**
> - All three devices in one line: **Photodiode = Reverse bias (measures light); LED = Forward bias (gives light); Solar cell = No bias (gives electricity).** If the direction of bias is asked in a question, this same sequence will work.

> **Avoid Confusion**
> - The color in an LED is determined by **E_g** (visible when E_g ≥ 1.8 eV); infrared LEDs have lower E_g (GaAs ≈ 1.4 eV). Do not reverse the bias in the two: LED is in forward bias, photodiode in reverse bias. And a solar cell does not even require bright sunlight; the only condition is hν > E_g.

## 11. The transistor: discovery, structure, working

Transistors replaced vacuum tubes and created modern electronics. Here, both "who, when" and "which part is how" are exam favorites.

| Scientist | Contribution | Year |
|---|---|---|
| John Bardeen and Walter Brattain (Bell Labs, USA) | First transistor: Point-contact transistor | 1947 |
| William Shockley | First junction transistor: Two p-n junctions connected back-to-back | 1951 |
| Shockley, Bardeen, Brattain | Nobel Prize in Physics for the discovery of transistor effect | 1956 |
| Nick Holonyak | Visible light LED | — |
| C. Zener | Zener diode named after him | — |

- The **point-contact** transistor discovered in 1947 was followed by the junction transistor. Now the junction transistor is called **BJT** (Bipolar Junction Transistor) and in common parlance it is called a "transistor". A transistor is an **active** circuit component. (NDA 2014)
- **Structure:** Three doped regions and two p-n junctions. **n-p-n:** Two n-sections (emitter, collector) and p in the middle (base); **p-n-p:** Two p-sections and n in the middle. In the symbol, the direction of the emitter arrow is the direction of conventional current. A semiconductor like Ge or Si is taken as the base material in making a transistor. (UPPSC 2016, Bihar Police SI 2001)

| Part | Size | Doping | Function |
|---|---|---|---|
| Emitter | Moderate | Heavy (highest) | Abundant supply of majority carriers |
| Base | Very thin | Lowest | Allowing carriers to pass towards the collector (Bihar Police Constable 2020) |
| Collector | Largest | Moderate | Collection of carriers |

- **Active state** (amplification): Emitter-base junction in **forward bias** and base-collector junction in **reverse bias**. Most carriers of the emitter cross the thin base and reach the collector; the base current remains very small. Therefore, **I_E = I_C + I_B** and I_C ≈ I_E.
- In the active state, the emitter-base junction behaves like **low resistance** and the base-collector junction like **high resistance**.
- In p-n-p, current flows from emitter to base and carriers are holes; in n-p-n, carriers are electrons and current flows from base to emitter. The polarity of the external supply for n-p-n is opposite to that of p-n-p.
- **Uses:** The transistor was originally invented as an **amplifier** and later as a switch too. In **hearing aids**, sound amplification is done by the transistor. It **increases the power of the signal while maintaining its shape**. (CAPF 2022, CGL 2016)
- n-p-n and p-n-p transistors are used in the detection and amplification of radio and audio signals. (CAPF 2022, CGL 2016)

> **Remember**
> - **Base = Thinnest + Lowest doped; Emitter = Heavily doped; Collector = Largest.** In amplifier, **EB forward, BC reverse.** I_B is very small, hence I_C ≈ I_E.

> **Avoid Confusion**
> - **Transistor invention date:** Standard answer 1947, Bardeen and Brattain (point-contact). Some exams also include Shockley and all three were honored in the 1956 Nobel, but the **junction transistor is Shockley's (1951)**. Also, a transistor does not **generate** power, it only increases the signal using battery energy.

## 12. Common-emitter configuration and parameters

A transistor has only three terminals, so one of the terminals must be kept common to both input and output. CE is the most popular.

- Three configurations: **Common Emitter (CE)**, **Common Base (CB)** and **Common Collector (CC)**. CE is used the most; and n-p-n silicon transistors are more prevalent.
- In CE, the **input** is between base-emitter and the **output** is between collector-emitter. **Input characteristic:** I_B versus V_BE at constant V_CE. **Output characteristic:** I_C versus V_CE at constant I_B. In Si transistors, V_BE ≈ 0.6–0.7 V; the input curve remains almost the same at V_CE ≈ 3–20 V.

| Quantity | Formula | Constant quantity | Note |
|---|---|---|---|
| Input resistance r_i | ΔV_BE/ΔI_B | V_CE | Hundreds to thousands of Ω; ac resistance |
| Output resistance r_o | ΔV_CE/ΔI_C | I_B | Very large (≈ 100 kΩ) |
| Current gain β_ac | ΔI_C/ΔI_B | V_CE | Large; small-signal gain A_i |
| dc gain β_dc | I_C/I_B | — | β_ac ≈ β_dc |

- **Output resistance** is large because the base-collector junction is reverse-biased. At the beginning of the curve (saturation) when this junction is not reverse-biased, the resistance remains very low.
- Since I_C increases almost linearly with I_B and I_C = 0 at I_B = 0, **β_ac ≈ β_dc**; β_dc works fine in calculations.
- In the initial part of this same output curve, the transistor is **saturated** and the current is determined by the supply voltage V_CC (= V_CE); in the active region, changing V_CE changes I_C very little.

> **CE formulas**
> - I_E = I_C + I_B; I_C ≈ I_E
> - β_dc = I_C/I_B; β_ac = (ΔI_C/ΔI_B) at constant V_CE
> - r_i = (ΔV_BE/ΔI_B) at constant V_CE; r_o = (ΔV_CE/ΔI_C) at constant I_B

> **Solved example: β and currents**
> - At constant V_CE, increasing I_B from 40 µA to 50 µA changes I_C from 4.0 mA to 5.2 mA. β_ac = ΔI_C/ΔI_B = 1.2 mA / 10 µA = 1200 µA / 10 µA = **120**. β_dc (at I_B = 50 µA) = 5.2 mA / 50 µA = 5200 / 50 = **104**; both are of the same order. Emitter current I_E = I_C + I_B = 5.2 + 0.05 = **5.25 mA**.

> **Avoid confusion**
> - β is **always much greater than 1**, never less than 1; whereas I_C/I_E is always slightly less than 1. Also, input resistance is **small** (hundreds of Ω to thousands of Ω) and output resistance is **large** (≈ 100 kΩ).

## 13. Transistor as switch and amplifier

The same transistor plays two different roles. The role is determined by which part of the transfer curve it is operated in.

| State | Input V_i | Output V_o | Use |
|---|---|---|---|
| Cut-off | < 0.6 V (Si); I_C = 0 | V_CC (high) | Switch "OFF" |
| Active | Above 0.6 V; I_C increases linearly | V_CC − I_C R_C; decreases linearly | Amplifier |
| Saturated | High input | Very close to zero, but never zero | Switch "ON" |

- **As a switch:** At low input, the transistor remains in cut-off (output high), and at high input, it is saturated (output almost zero). That is, low input → high output, high input → low output. Switch circuits are designed so that the transistor does not stay in the active state.
- **As an amplifier:** The operating point is kept in the middle of the active region. Since output V_o = V_CC − I_C R_C, an increase in input causes the output to decrease: **output is out of phase with the input by 180°** and the voltage gain is negative.
- **A transistor increases the power of a signal while maintaining its shape.** This power comes from the battery; the transistor is not a power generator. The ac input is superimposed on the dc bias, and large capacitors block dc, allowing only ac changes to be taken at the input and output. (CAPF 2022)
- **Gains:** A_v = −β_ac R_C/R_B and power gain A_p = β_ac × A_v (in magnitude); since both β_ac and A_v are greater than 1, the power gain is high.

> **Amplifier formulas**
> - V_o = V_CC − I_C R_C
> - A_v = ΔV_o/ΔV_i = −β_ac R_C/R_B; A_p = β_ac × A_v

> **Solved example 1: Amplifier gain**
> - In a CE amplifier, β_ac = 100, R_C = 3 kΩ, R_B = 10 kΩ. A_v = −β_ac R_C/R_B = −100 × 3/10 = **−30**; the negative sign means the output is out of phase with the input. Power gain A_p = 100 × 30 = **3000** (magnitude).

> **Solved example 2: When will the transistor turn "ON"**
> - V_CC = 6 V, R_C = 2 kΩ, R_B = 100 kΩ, β_dc = 100. At saturation, assume V_CE = 0 and V_BE = 0.8 V. Then I_C = V_CC/R_C = 6 V/2 kΩ = 3 mA; minimum I_B = I_C/β = 3 mA/100 = 30 µA. For saturation, input V_i = I_B R_B + V_BE = 30 µA × 100 kΩ + 0.8 = 3.0 + 0.8 = **3.8 V**. The switch is "ON" for inputs higher than this, and "OFF" for inputs less than 0.6 V.

> **Trick**
> - **Switch = cut-off and saturation; Amplifier = active.** Also, a CE amplifier always **inverts** the input, hence the negative sign on A_v; this same sign is useful when questions ask for "phase difference".

## 14. Feedback, oscillators and communication components

What happens when the output of an amplifier is fed back to the input, and what exam facts emerge from these concepts is summarized here.

- An **oscillator** provides an ac output without an external input, meaning it is a self-sustained amplifier. A fraction of the output is fed back **in phase with the input** (**positive feedback**), via inductive coupling or LC/RC circuits.
- **Negative feedback** (in amplifiers) **increases** bandwidth and **reduces** noise. (SSC Matric 2008)
- **Tank circuit:** A tuned circuit (parallel) made of capacitance C and inductance L; oscillation frequency ν = 1/(2π√(LC)). If the tank is towards the collector, it is a tuned-collector oscillator; other types: Colpitts, Hartley, RC oscillator. (CGL 2002)
- The condition to sustain oscillations is the **Barkhausen criterion**: A·β′ = 1.
- **Quartz crystal oscillator:** In a clock, quartz works on the **piezoelectric effect**, and in an electronic clock, the crystal oscillator acts as the pendulum. (SSC Section Officer (Audit) 2005, UPSC 1994, UPSC 1993)
- **Elements of communication:** The three basic units of an electronic communication system are **transmitter, transmission channel, and receiver**. **Noise** refers to unwanted signals that interfere with the transmission and processing of message signals.
- **CRT** (cathode ray tube) is a vacuum tube that focuses an electron beam onto a phosphor-coated glass screen. (CGL 2023)

> **Remember**
> - Positive feedback (in **same** phase as input) → **oscillation**; Negative feedback → stability, **higher bandwidth, lower noise**. Quartz clock = piezoelectric effect.

## 15. Digital electronics and logic gates

The language of computers is made of 0 and 1. A gate is a small circuit that performs logical operations on these digits.

- **Analog (continuous) signal** varies continuously with time; a **digital signal** has only two voltage levels: **0** (such as 0 V) and **1** (such as 5 V). These are represented by binary digits.
- A **gate** is a digital circuit that has a fixed logical relationship between input and output and controls the flow of information. **AND, OR, and NAND** are all logic gates; the five major gates are **NOT, AND, OR, NAND, NOR**. (SSC JE 2018)
- Uses: calculators, digital clocks, computers, robots, industrial controls, and telecommunications. A household light switch is a direct example of a digital circuit: bulb glowing = 1, off = 0.

| Gate | Inputs | When is output 1 | Note |
|---|---|---|---|
| NOT | 1 | Input is 0 | Inverter; can be built using a **single transistor** (CGL 2013) |
| OR | 2 or more | Any input is 1 | — |
| AND | 2 or more | All inputs are 1 | — |
| NAND | 2 or more | Both inputs are not 1 | AND + NOT; universal |
| NOR | 2 or more | both inputs are 0 | OR + NOT; universal |

| A | B | AND | OR |
|---|---|---|---|
| 0 | 0 | 0 | 0 |
| 0 | 1 | 0 | 1 |
| 1 | 0 | 0 | 1 |
| 1 | 1 | 1 | 1 |

| A | B | NAND | NOR |
|---|---|---|---|
| 0 | 0 | 1 | 1 |
| 0 | 1 | 1 | 0 |
| 1 | 0 | 1 | 0 |
| 1 | 1 | 0 | 0 |

- **NOT:** A = 0 → Y = 1; A = 1 → Y = 0.
- **Universal gates:** AND, OR and NOT can all be built using only NAND (or only NOR) gates. Due to this, they are called "universal building blocks".
- A minimum of **4 NAND gates** are required to make an **Ex-OR function**.

> **Trick**
> - **AND = "All 1s give 1", OR = "Even one 1 gives 1"; NAND and NOR are the exact opposites of these.** In the truth table, the four rows of NAND are the reverse of AND, and NOR is the reverse of OR.

> **Example solution: Gate output**
> - If inputs A = 1, B = 0: AND = 0, OR = 1, NAND = 1, NOR = 0. If A = 1 is first passed through a NOT gate, it becomes 0, and then when (0, 0) is passed into the OR gate, the output will be 0.

> **Avoid confusion**
> - The output of NAND is 0 **only** at (1, 1), whereas the output of NOR is 1 **only** at (0, 0). The NOT gate has only **one** input (the others have two or more).

## 16. Integrated circuits and the road from valves

The final link: from scattered components to a single chip. The limitations of vacuum tubes are the exact reason for this entire journey.

- **Earlier approach:** Choosing diodes, transistors, R, L, C separately and soldering them with wires. Such circuits were bulky, less reliable, and less shock-resistant.
- **Integrated Circuit (IC):** Fabricating the entire circuit (including passive components R, C and active devices like diodes, transistors) on a single small block of semiconductor (chip). The most popular technology is **monolithic IC**. ICs are of two types: linear (analog, such as operational amplifiers) and digital. Computer **IC chips** are made of **silicon**. (UKPSC 2006)
- **Levels of integration:** SSI (≲ 10 gates), MSI (≲ 100), LSI (≲ 1000), VLSI (> 1000 gates).
- **Limitation:** **A transformer cannot be fabricated inside an IC.** (CGL 2016)

| Comparison | Vacuum tube (valve) | Semiconductor device |
|---|---|---|
| Source of electrons | Heated cathode; vacuum required | Inside the solid itself; no heating/vacuum needed |
| Size and power | Large, high power, ~100 V | Small, low power and low voltage |
| Lifespan and reliability | Low | Long lifespan, high reliability |
| Examples | Diode, triode (3 electrodes), tetrode (4), pentode (5), CRT | p-n junction diode, transistor, IC, LCD (CGL 2023) |

- In a vacuum tube, electrons flow only from cathode to anode, which is why they are called **valves**. A vacuum is needed so that electrons do not lose energy by colliding with air molecules.
- The foundation of solid-state semiconductor electronics was laid around **1930**, when it was realized that the number of carriers and their direction of flow in semiconductors and their junctions could be controlled. Light, heat, or a small voltage can change the number of carriers.
- Even before semiconductor theory was understood, **radio-wave detectors** had already been built by attaching metal contacts to natural **galena (PbS)** crystals.
- **Interesting:** In summary, a solar cell has also been referred to as an "efficient photodiode"; and a diode is used as a rectifier, while a transistor is used for signal identification and amplification. (UPSSSC 2021, CGL 2016, CHSL 2016 +1)

> **Final revision: At a glance**
> - **Semiconductor:** resistance decreases as temperature rises; Si, Ge, Se, GaAs; krypton and quartz are not. **Doping:** 5-valent (pentavalent: As, Sb, P) = n-type; 3-valent (trivalent: B, Al, In, Ga) = p-type.
> - **Diode:** Rectifier; Ge ≈ 0.2 V, Si ≈ 0.7 V; depletion region widens in reverse bias. **Zener:** Voltage regulator. **LED:** Forward bias, electroluminescence. **Solar cell:** Mainly Si.
> - **Transistor:** Base is least doped; amplifier/switch; 1947 Bardeen-Brattain. **Logic:** NAND and NOR are universal; NOT uses a single transistor; Ex-OR uses 4 NANDs.
