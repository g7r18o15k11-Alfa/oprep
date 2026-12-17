# 1.8 Electrochemistry

> This is a **Master Note**: A compilation of the essence of all **NCERT books from Class 6 to 12** on this topic and facts asked in **previous competitive exams** (from 10th-level to graduate-level — Constable, Sub-Inspector, SSC, Railways, BPSC, UPSC). Where sources differ, the **NCERT** is considered the standard.

Electrochemistry is the field where electricity and chemical reactions drive each other: sometimes current breaks down substances or deposits metal, and sometimes a reaction creates a battery to provide current. In this topic, you will move in a single chain from electrolytes to electrolysis, electroplating, Faraday, galvanic cells, electrode potential, batteries, and fuel cells. Questions related to torch cells, vehicle batteries, and plating appear repeatedly in Railways, SSC, state exams, and UPSC Prelims.

## 1. Conductivity and Electrolytes

First, see why a solution conducts electricity; the entire electrochemistry that follows is based on this ion-picture.

- **Distilled water** is a **poor conductor** because it is free of salts; water from taps, handpumps, or wells is a **good conductor** due to dissolved mineral salts. As soon as a **pinch of salt** is dissolved in distilled water, it becomes a good conductor.
- Most liquids that conduct electricity are solutions of **acids, bases, and salts** (like lemon juice), whereas an aqueous solution of **sugar** **does not conduct** because sugar **does not form ions** in water. (Bihar Police SI 2012)
- Under special circumstances (like air during lightning), most substances conduct current, so it is more accurate to call substances **good conductors** and **poor conductors**.
- **Michael Faraday** divided substances into two categories: **electrolytes**, in whose aqueous solutions current flows, and **non-electrolytes**, in whose solutions it does not. Then, electrolytes were divided into **strong** (almost completely ionized in water) and **weak** (only partially ionized).
- In an electrolyte, current flows due to the **flow of positive and negative ions**; acids, bases, and salts are all electrolytes.
- **NaCl** is ionized almost **100%** (Na⁺, Cl⁻), whereas **acetic (ethanoic) acid** CH₃COOH is ionized only about **5%**; therefore, it is a **weak electrolyte**, and its solution contains both ions and undissociated molecules (**ionic equilibrium**).
- The degree of dissociation depends on the **dilution** of the solution; increasing the **concentration** of NaCl increases the conductivity of the solution. (CHSL 2013)
- In ionic conduction, ions are the carriers, and in metals, electrons are; conductivity (κ) is measured in SI units as **S m⁻¹** (unit conversion: 1 S cm⁻¹ equals 100 S m⁻¹). Based on this, substances are called **conductors, insulators, semiconductors**, and metals-alloys fall into the conductor category due to their high conductivity.

| Category | What happens in aqueous solution | Example |
|---|---|---|
| Strong electrolyte | Almost complete ionization (NaCl ≈ 100%) | Sodium chloride |
| Weak electrolyte | Partial ionization, equilibrium between ions and molecules (acetic acid ≈ 5%) | Acetic (ethanoic) acid |
| Non-electrolyte | No ions formed, no current flows | Sugar (Bihar Police SI 2012) |

## 2. Electrolysis

When current is passed through a conducting solution or molten substance, a reaction occurs at the electrodes; this is called electrolysis.

- In electrolysis, **electrical energy** is converted into **chemical energy**; this is a **dissociation (decomposition)** reaction and is **endothermic** because it absorbs energy.
- **Oxidation** occurs at the **anode** and **reduction** at the **cathode**. In electrolysis, electrodes are usually made of **graphite** because it is a good conductor of electricity. (NDA 2015)
- **Electrolysis of water:** Hydrogen is released at the cathode and oxygen at the anode, volume ratio **H₂ : O₂ = 2 : 1**. In **1800**, **William Nicholson** demonstrated this; oxygen bubbles form at the electrode connected to the **positive terminal**. (NTPC 2026)
- The reaction depends on the solution and the electrode. When current is passed through a **potato** using two **copper wires**, a **blue-green spot** forms around the wire connected to the **positive terminal** (copper ions), but not at the other; this is used to identify the positive end of a hidden battery.
- Products depend on the **state** of the substance (molten/aqueous) and the **type of electrode**. An **inert electrode** (Pt, Au) is only a source or sink of electrons; a **reactive electrode** participates in the reaction itself.
- Some reactions are possible but very slow; the additional potential applied to drive them is called **overpotential**.

| Electrolyte | Cathode (Reduction) | Anode (Oxidation) | Note |
|---|---|---|---|
| Molten NaCl | Sodium metal (Na⁺ + e⁻ → Na) | Chlorine gas | Only one cation and one anion, hence direct result |
| Aqueous NaCl | H₂ (reduction of water/H⁺, E° = 0.00 V vs Na⁺ −2.71 V) | Cl₂ (Cl⁻ 1.36 V vs water 1.23 V; Cl₂ due to oxygen overpotential) | NaOH is also formed at the end; overall: 2Cl⁻ + 2H₂O → 2OH⁻ + H₂ + Cl₂ (external emf greater than 2.2 V) |
| Dilute H₂SO₄ | H₂ | O₂ (oxidation of water, E° = 1.23 V) | At high concentration, the second reaction with 1.96 V is preferred |
| Water (acidified) | H₂ | O₂ | Volume 2 : 1 (NTPC 2026) |

> **Trick to remember Anode-Cathode**
> - **AN-OX, RED-CAT**: Oxidation at Anode, Reduction at Cathode. This rule is the same for both galvanic and electrolytic cells.

## 3. Industrial Applications of Electrolysis

Substances that cannot be produced by chemical reducing agents are produced by electricity.

| Product | Substance electrolyzed | Key points |
|---|---|---|
| **Sodium, Magnesium, Calcium** | Their molten chlorides | Carbon cannot reduce their oxides (high affinity for oxygen); metal deposits at the cathode |
| **Aluminium** | Al₂O₃ (with cryolite) | Cryolite (Na₃AlF₆) or CaF₂ is a flux: lowers melting point and provides conductivity. Steel vessel with carbon lining is cathode, graphite anode. At cathode Al³⁺ + 3e⁻ → Al; at anode O²⁻ to CO/CO₂. Overall 2Al₂O₃ + 3C → 4Al + 3CO₂; Hall-Heroult process |
| **NaOH, Cl₂, H₂** | Brine (salt water) | Chlor-alkali process: 2Cl⁻ + 2H₂O → 2OH⁻ + H₂ + Cl₂; chlorine at anode, hydrogen as byproduct at cathode |
| **NaOH (Castner-Kellner cell)** | Brine | Mercury cathode, carbon anode; sodium discharges on mercury |
| **H₂ and O₂** | Water / acidified water / warm Ba(OH)₂ solution | Platinum electrodes; about 4% of hydrogen production is from electrolysis of aqueous solutions |
| **KMnO₄ (Potassium permanganate)** | Manganate(VI) in alkaline solution | Electrolytic oxidation |
| **Alkane (Kolbe method)** | Aqueous solution of Na/K salt of carboxylic acid | Alkane at anode; carbon number is double that of the alkyl group |

- Source-ratio of hydrogen obtained from electrolysis: Petro-chemicals ≈ 77%, coal ≈ 18%, aqueous solution ≈ 4%, others ≈ 1%.

## 4. Refining, Electroplating and Anodising

Here, the same electrolysis performs two tasks: refining impure metal and electroplating one metal onto another object.

- **Electrolytic refining:** Metals like Cu, Zn, Sn, Ni, Ag, Au are purified. **Impure metal is anode**, a **pure thin strip of the same metal is cathode**, and a salt solution of the same metal is the electrolyte. The anode dissolves, and an equal amount of pure metal deposits at the cathode; insoluble impurities settle as **anode mud**.
- **Refining of copper:** The electrolyte is an **acidified copper sulphate** solution; impure copper is the anode and pure copper is the cathode. (NDA 2020)
- **Electroplating:** The process of depositing a layer of a desired metal on an object using electric current. The **object** becomes the **cathode** (negative terminal) and the **pure metal for coating** becomes the **anode** (positive terminal). In the case of copper, deposition occurs at the terminal connected to the **negative terminal**. (CGL 2017)
- Commonly, **chromium, copper, and nickel** are used in plating; the disposal of used plating solutions from factories is a major problem. (SSC FCI Assistant 2012)
- In **tin cans**, iron is coated with tin (tin is less reactive than iron). Coating cheap metals with gold or silver makes jewellery look like gold or silver. A solution of **potassium auricyanide** is used in **gold plating**. (CDS 2011, SSC Matric 2002)
- **Anodising:** A clean **aluminium** object is the **anode**, and the electrolyte is **dilute sulphuric acid**; the **oxygen** released at the anode reacts with aluminium to form a **protective oxide layer**. (CDS 2023)

| Plating task | Cathode (negative terminal) | Anode (positive terminal) | Electrolyte / Remark |
|---|---|---|---|
| Nickel on spoon | Spoon | Pure nickel rod | Nickel salt solution (SSC Stenographer 2011) |
| Zinc on vessel | Vessel | Pure zinc | Zinc salt solution (BPSC 2003) |
| Gold on copper/nickel jewellery | Jewellery | Gold | Potassium auricyanide solution; thin layer of gold on jewellery (CDS 2011, SSC Matric 2002) |
| Refining of copper | Pure copper strip | Impure copper | Acidified copper sulphate (NDA 2020) |
| Anodising | (Metal container) | Aluminium object | Dilute H₂SO₄; protective oxide layer (CDS 2023) |

## 5. Faraday and the Laws of Electrolysis

Faraday was the first to measure electrolysis quantitatively.

- The laws of electrolysis were given by **Michael Faraday** (1791-1867); he published them in **1833-34** (discovery of laws in 1834), and he was the first scientist to describe their quantitative aspect.
- **First Law:** The amount of chemical decomposition is **proportional** to the amount of electricity passed. **Second Law:** The amounts of substances liberated by the same quantity of electricity are proportional to their **chemical equivalent mass** (atomic mass ÷ electrons involved in reduction).
- **Q = I × t** (Coulomb = Ampere × second); the charge of one electron is **1.6021 × 10⁻¹⁹ C**, one mole of electrons is approximately **96487 C**, i.e., the **Faraday constant** F; one mole of Ag⁺ requires one mole of electrons for reduction.
- The **Faraday constant is a universal constant**, meaning it is the same for every substance. (BPSC 2020)
- Charge is quantised (q = ne), a hint first provided by Faraday's laws; **Millikan** proved this experimentally in **1912**.
- Other works of Faraday: discovery of **electromagnetic induction**, discovery of benzene, rotation of the plane of polarisation in an electric field; he became the Director of the Royal Institution laboratories in 1825 and the first Fullerian Professor in 1833.

## 6. Cells, Batteries and the Galvanic Cell

Now the reverse direction: electricity from chemical reactions. First the foundation of the torch cell, then the Daniell cell.

- A device that converts **chemical energy into electrical energy** is an **electric cell (battery)**; a **Galvanic (voltaic) cell** performs this task through a spontaneous **redox** reaction. Electrons do not travel directly but through an external wire, so the transfer of the reaction is indirect. (Bihar Police Constable 2026, NTPC 2017, MTS 2016 +1)
- In a cell, the **metal cap is the positive (+)** terminal and the **metal disc is the negative (−)** terminal; the cell stops working when the chemicals inside are exhausted.
- In a cell symbol, the **long line is positive**, and the **short thick line is negative**. Two or more cells connected together (positive of one to the negative of another) form a **battery**.
- **Daniell cell:** Zn(s) + Cu²⁺(aq) → Zn²⁺(aq) + Cu(s); potential at 1 M concentration is **1.1 V**. Placing zinc directly into copper sulphate releases heat, but in a setup with separate beakers and a salt bridge, the same energy is converted into electricity.
- **Half-cell (redox couple):** **Oxidation** at the Zn electrode (anode, negative), **reduction** at the Cu electrode (cathode, positive). Electrons flow in the external wire from **anode to cathode**, current direction is opposite.
- **Salt bridge** (KCl or NH₄NO₃ in agar-jelly) provides electrical contact between both solutions **without mixing** them and completes the internal circuit through ion flow; not needed if both electrodes are in the same electrolyte.
- Apply an opposing external potential to the Daniell cell: at **< 1.1 V** the cell functions, at **= 1.1 V** current stops, at **> 1.1 V** the reaction **reverses** and it becomes an **electrolytic cell**.
- **Cell representation convention:** Anode on the **left**, cathode on the **right**; **E(cell) = E(right) − E(left)**; the potential of a single half-cell cannot be measured.

| Point | Galvanic cell | Electrolytic cell |
|---|---|---|
| Energy conversion | Chemical → Electrical | Electrical → Chemical |
| Reaction | Spontaneous redox | Non-spontaneous reaction driven by current |
| Anode | Negative (oxidation) | Positive (oxidation) |
| Cathode | Positive (reduction) | Negative (reduction) |
| Example | Daniell cell, dry cell, accumulator (during discharge) | Electrolysis of water, electroplating, refining |

> **Common confusion: Sign of anode changes**
> - The anode is the electrode where **oxidation** occurs. In a **galvanic cell it is negative**, whereas in an **electrolytic cell it is positive**. The sign changes, not the rule of oxidation.

## 7. Electrode Potential, Nernst Equation and Gibbs Energy

This section is asked up to the graduate level: identifying the direction and stability of a reaction from standard potential.

- **Electrode potential** is the potential difference between the electrode and the electrolyte; when all species are at **1 M** (or **1 bar** for gases) and **298 K**, it is the **standard electrode potential (E°)**. According to **IUPAC**, standard reduction potential is now called standard electrode potential.
- **Standard Hydrogen Electrode (SHE)**: notation Pt(s)|H₂(g)|H⁺(aq); by convention, its potential is **0.00 V** at all temperatures; it has platinum-black coated on the Pt surface, with gas at 1 bar and H⁺ at 1 M.
- Relative to SHE, **E°(Cu²⁺/Cu) = +0.34 V**, **E°(Zn²⁺/Zn) = −0.76 V**, therefore **E° = 1.10 V** for the Daniell cell.
- **Positive E°:** reduced form is more stable than H₂; therefore **copper does not dissolve in HCl** (nitrate oxidizes it in HNO₃). **Negative E°:** H⁺ can oxidize that metal, like Zn. Negative E° = stronger reducing agent than H⁺/H₂.
- **F₂/F⁻** has the highest E°: **F₂ is the strongest oxidizing agent**, F⁻ is the weakest reducing agent. **Li⁺/Li** has the lowest E°: **Li is the strongest reducing agent in aqueous solution**. E° decreases from top to bottom in the table. Pt and Au are **inert electrodes**.
- **Nernst equation** gives potential at any concentration: **E(cell) = E°(cell) − (RT/nF) ln Q**; at 298 K **E(cell) = E° − (0.059/n) log Q** (Q = product of concentrations of products raised to power ÷ reactants; concentration of solids is 1). At **equilibrium** E = 0 and **E° = (0.059/n) log Kc**. (R = 8.314 J K⁻¹ mol⁻¹, F ≈ 96487 C mol⁻¹, T in Kelvin). For Daniell cell **Kc ≈ 2 × 10³⁷** (298 K).
- **ΔG = −nFE(cell)**: reversible work is equal to the decrease in Gibbs energy. Cell E° is used in pH, solubility product, equilibrium constant, and potentiometric titrations.
- **d-block:** E° of M²⁺/M generally becomes less negative; Mn, Ni, Zn are exceptions (d⁵ in Mn²⁺, d¹⁰ in Zn²⁺, high hydration of Ni); E° of Cu is positive (+0.34 V).
- Field of **electrochemistry**: electricity from spontaneous reactions and non-spontaneous reactions from electricity; chemicals like metals, NaOH, chlorine, and fluorine are produced this way.

| Redox couple | E° (298 K) | Meaning |
|---|---|---|
| H⁺/H₂ (SHE) | 0.00 V | Reference, zero by convention |
| F₂/F⁻ | +2.87 V | Highest: F₂ is the strongest oxidizing agent |
| MnO₄⁻/Mn²⁺ (acidic) | +1.51 V | Strong oxidizing agent |
| Cl₂/Cl⁻ | +1.36 V | Higher than water (1.23 V) at the anode of aqueous NaCl, yet Cl₂ is formed |
| O₂/H₂O | +1.23 V | Oxidation of water |
| Ag⁺/Ag | +0.80 V | More positive than Cu |
| Cu²⁺/Cu | +0.34 V | Weaker reducing agent than H₂; Cu does not dissolve in HCl |
| Pb²⁺/Pb | −0.13 V | Stronger reducing agent than H⁺ |
| Fe²⁺/Fe | −0.44 V | Stronger reducing agent than H⁺ |
| Zn²⁺/Zn | −0.76 V | Stronger reducing agent than H₂; Zn is oxidized by H⁺ |
| Al³⁺/Al | −1.66 V | Strong reducing agent |
| Mg²⁺/Mg | −2.36 V | Strong reducing agent |
| Na⁺/Na | −2.71 V | Much lower than water/H⁺; Na does not deposit in aqueous solution |
| Ca²⁺/Ca, K⁺/K | −2.87 V, −2.93 V | Extremely strong reducing agents |
| Li⁺/Li | −3.05 V | Lowest: Li is the strongest reducing agent in aqueous solution |

## 8. Primary Batteries

In a primary cell, the reaction occurs only once; cells for torches, clocks, and bells belong to this category.

- A battery should be light, compact, and have a nearly **constant voltage**; there are two main categories: **primary** and **storage (secondary)**.
- **Primary cells** are used once and **cannot** be recharged. A **dry cell** is not rechargeable because the reaction occurring in it is **irreversible**. (NDA 2012, UPPSC 2003)
- **Dry (Leclanché) cell:** Operates on a spontaneous redox reaction; it is a **zinc-carbon cell**. The **zinc container is the anode (negative pole)** and the **carbon (graphite) rod is the cathode (positive pole)**. (MTS 2016, UPPSC 2010, SSC Section Officer (Audit) 2001 +1)
- Electrolyte: A moist paste of **ammonium chloride (NH₄Cl)** and **zinc chloride (ZnCl₂)**; **manganese dioxide (MnO₂)** acts as a **depolarizer** (Mn +4 → +3); the formed NH₃ reacts with Zn²⁺ to form [Zn(NH₃)₄]²⁺; potential ≈ **1.5 V**. (Bihar Police SI 2020, Bihar Police Constable 2020, JPSC 2010 +1)
- Uses: Dry cell in **torches**; Leclanché cell in **electric alarms (bells)**; transistors and clocks. (BSSC 2018)
- **Mercury cell:** Used in low-power devices like hearing aids and watches; potential ≈ **1.35 V** and remains **constant** throughout its life, because the concentration of no ion changes in the overall reaction Zn(Hg) + HgO → ZnO + Hg.

| Cell | Anode | Cathode | Electrolyte | Potential | Uses |
|---|---|---|---|---|---|
| Dry (Leclanché) | Zinc container | Graphite rod + MnO₂ + carbon | Moist paste of NH₄Cl + ZnCl₂ | ≈ 1.5 V | Torches, bells, clocks, transistors (Bihar Police SI 2020, Bihar Police Constable 2020, BSSC 2018 +4) |
| Mercury cell | Zn-Hg amalgam | HgO + carbon | Paste of KOH + ZnO | ≈ 1.35 V (constant) | Hearing aids, watches |

> **Dry cell: At a glance**
> - Dry cell = **Zn (anode, negative) + C (cathode, positive)**; **NH₄Cl + ZnCl₂** in paste; depolarizer **MnO₂**; **not** rechargeable; used in torches/bells/clocks as a current source.

## 9. Secondary (Storage) Batteries

Storage cells can be recharged repeatedly; most exam questions are based on vehicle batteries.

- **Storage (secondary) cells** are **recharged** by passing current in the opposite direction; the **lead storage** battery of vehicles is a secondary cell.
- **Lead** is used in **storage batteries**: **Anode Pb**, **cathode PbO₂** (in lead grids), and electrolyte **38% dilute sulfuric acid (H₂SO₄)**; overall reaction Pb + PbO₂ + 2H₂SO₄ → 2PbSO₄ + 2H₂O. During **discharge**, Pb + SO₄²⁻ → PbSO₄ + 2e⁻ at the anode and PbO₂ + SO₄²⁻ + 4H⁺ + 2e⁻ → PbSO₄ + 2H₂O at the cathode; the reaction reverses upon **charging**. (CGL 2019, SSC Stenographer 2017, UPPSC 2016 +5)
- **Sulfuric acid** is used in storage cells, **not hydrochloric acid**. Lead-acid cells are not used in **watches** (dry or mercury cells are used for watches). (UPPSC 1998)
- **Nickel-cadmium battery** (Ni-Cd) is rechargeable; electrodes are **nickel and cadmium**; used in torches, shavers, **calculators, cordless appliances, transistors**. Its lifespan is longer than a lead storage battery but it is more expensive. The electrolyte is **moist NaOH/KOH**; the overall discharge reaction is **Cd + 2Ni(OH)₃ → CdO + 2Ni(OH)₂ + H₂O**. (UKPSC 2016, CGL 2005, UPSC 1995)
- The statement "sulfuric acid in household batteries" applies only to **lead storage** batteries; dry cells contain a paste of NH₄Cl/ZnCl₂.
- **Volta** (1745-1827) created the first **voltaic pile**, in which moist cardboard discs between metal discs served as the electrolyte.

| Battery | Type | Electrode / Material | Electrolyte | Main uses |
|---|---|---|---|---|
| Lead-acid accumulator | Secondary (rechargeable) | Anode Pb; Cathode PbO₂ | 38% H₂SO₄ | Vehicles, inverter (CGL 2019, SSC Stenographer 2017, UPPSC 2016 +5) |
| Nickel-cadmium | Secondary | Nickel, cadmium | Moist NaOH / KOH | Torch, shaver, calculator, transistor (UKPSC 2016, CGL 2005, UPSC 1995) |
| Dry cell | Primary | Zn container; Graphite + MnO₂ | NH₄Cl + ZnCl₂ | Torch, bell, clock (NDA 2012) |

> **Formula for lead-battery**
> - Vehicle battery = **Lead + Lead-dioxide + Sulphuric acid**, and it is **rechargeable (secondary)**. If "HCl" or "clock" is an option in the same question, it is incorrect.

## 10. Fuel Cells

In a fuel cell, fuel does not burn; it provides electricity directly; therefore, it is an example of clean energy.

- **Hydrogen-oxygen fuel cell** generates electricity from H₂ and O₂; a cell running on pure hydrogen gives only **heat and water** as by-products and produces **Direct Current (DC)**. (UPSC 2015)
- The emission (exhaust) of a **hydrogen fuel cell vehicle** is only **water (H₂O)**; these are **pollution-free** and have progressed due to the development of catalysts and electrolytes. (UPPSC 2021)
- **Reactions (alkaline H₂-O₂ cell):** At cathode **O₂ + 2H₂O + 4e⁻ → 4OH⁻**, at anode **2H₂ + 4OH⁻ → 4H₂O + 4e⁻**; overall **2H₂ + O₂ → 2H₂O**. Electrodes are of **porous carbon**, electrolyte is **concentrated aqueous NaOH**, and fine **Pt or Pd** catalyst is used to speed up the reaction.
- This cell provided electricity in the **Apollo** space program, and the water produced was used by astronauts for drinking. **Efficiency is about 70%**, whereas thermal power plants are about 40%. Besides H₂, methane and methanol can also be used as fuel.

## 11. EMF, Internal Resistance and Combination of Cells

This small part of physics explains what the cell voltage actually is.

- **emf (electromotive force)** is the **potential difference** between the positive and negative electrodes in an open circuit; it is not a force, the name is historical. The heat generated in the external resistance comes from the **chemical energy** of the electrolyte.
- The finite resistance **r** of the electrolyte is the **internal resistance** of the cell; at R = 0, maximum current **I = ε/r**; if ε ≫ Ir, then r is negligible. The internal resistance of a **dry cell** is much higher than that of an ordinary electrolytic cell.
- Cells can be connected in **series** (positive of one to the negative of the next) or **parallel** (all positives together, all negatives together) and can be replaced by an **equivalent cell** just like resistors.

> **Worth remembering**
> - In a galvanic cell, **electrons flow anode → cathode**, **current flows cathode → anode**. The cell's **E° = E°(cathode) − E°(anode)**, for Daniell cell it is **1.10 V**; therefore, the emf of the cell comes out to be positive.
