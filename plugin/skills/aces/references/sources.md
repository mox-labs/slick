# The works behind this skill

Open this when a rule here meets a real objection and you or the person want to read the argument where it was made, or to
judge how much weight it can bear. The pages can be used without it.

## How far to trust them

Most of this is argument from experience. Parnas compared two designs of one small program and described one avionics project;
Cockburn reports a handful of cases; much of the interface advice is one organization's practice. Little of it has been tested in
a controlled study, and where one exists the page gives its setup. Several works that seem to agree are not independent: the
Parnas papers are one line of thought, and so are Doyle's with his co-authors. The studies of models and tools are mostly on
their authors' own benchmarks, many are preprints, and they measure tool calls. Carrying them over to component contracts is
our reading.

## Where to cut, and how structure decays

- Parnas 1971 and 1972, *On the Criteria To Be Used in Decomposing Systems into Modules*; 1972, *A Technique for Software Module
  Specification with Examples*; 1976, *On the Design and Development of Program Families*; 1979, *Designing Software for Ease of
  Extension and Contraction*; 1994, *Software Aging*. Parnas, Clements and Weiss 1985, *The Modular Structure of Complex Systems*.
- Dijkstra 1968, *The Structure of the "THE"-Multiprogramming System*; 1970, *Notes on Structured Programming* (EWD249).
- Simon 1962, *The Architecture of Complexity*. Alexander 1965, *A City is Not a Tree*. Conway 1968, *How Do Committees Invent?*
- Brooks 1975, *The Mythical Man-Month*; 1987, *No Silver Bullet*. Gabriel 1991, on "worse is better".
- Perry and Wolf 1992, *Foundations for the Study of Software Architecture*. Garlan and Shaw 1993, *An Introduction to Software
  Architecture*.
- Lehman 1980, *Programs, Life Cycles, and Laws of Software Evolution*; 1996, *Laws of Software Evolution Revisited*.
- MacCormack, Rusnak and Baldwin 2006, *Exploring the Structure of Complex Software Designs*. Ali et al. 2018, *Architecture
  Consistency: State of the Practice, Challenges and Requirements*. Nayebi et al. 2019, *A Longitudinal Study of Identifying and
  Paying Down Architectural Debt*. Le et al. 2021, *Architectural Decay as Predictor of Issue- and Change-Proneness*. Li et al.
  2022, *Symptoms of Architecture Erosion in Code Reviews*. These observe one project or a few, or find correlations.

## Finding a form that fits

- Alexander 1964, *Notes on the Synthesis of Form*, and his 1996 talk *The Origins of Pattern Theory*, in which he sets the
  formal method aside. Simon 1996, *The Sciences of the Artificial*. Baldwin 2018, draft chapters of *Design Rules*, volume 2.
- Cross 1982, *Designerly Ways of Knowing*. Dorst and Cross 2001, *Creativity in the Design Process: Co-evolution of
  Problem-Solution* (nine designers, one task).

The plan file, its fields and the limit of three rounds are our own practice, built on these.

## Ports, interfaces and types

- Cockburn 2005, *Hexagonal (Ports and Adapters) Architecture*, and his 2020 interview with Garrido de Paz. Seemann 2011,
  *Dependency Injection in .NET*. Slater 2025, arXiv:2512.04273 (one pilot of fifteen runs).
- Lampson 1983, *Hints for Computer System Design*; 2021, *Hints and Principles for Computer System Design*. Britton, Parker and
  Parnas 1981, *A Procedure for Designing Abstract Interfaces for Device Interface Modules*.
- Liskov and Zilles 1974, *Programming with Abstract Data Types*. Liskov 1987, *Data Abstraction and Hierarchy*. Liskov and Wing
  1994, *A Behavioral Notion of Subtyping*. Meyer 1992, *Applying "Design by Contract"*. Wadler 1998, *The Expression Problem*.
  Kiczales et al. 1997, *Aspect-Oriented Programming*.
- Bloch 2006, *How to Design a Good API and Why it Matters*. Henning 2009, *API Design Matters*. Clarke 2004, *Measuring API
  Usability*. Green and Petre 1996, *Usability Analysis of Visual Programming Environments*. Myers and Stylos 2016, *Improving API
  Usability*. Hyrum's Law, as stated by Wright.
- Fielding 2000, *Architectural Styles and the Design of Network-based Software Architectures*, chapters 2 and 5.
- Google's AIP-121, 180, 185 and 193; the Protocol Buffers guides and buf; Semantic Versioning 2.0.0; RFC 9413; PEP 544; the
  Kubernetes API conventions; Confluent on schema evolution; Leach 2017, on versioning at Stripe.

## Extension points, adaptability and wiring

- Envoy and the xDS protocol; pluggy; stevedore; the Python entry points specification; the Kubernetes pages on extension.
- The Language Server Protocol 3.17, the Model Context Protocol, and HTTP's content negotiation (RFC 9110), for parties that
  differ in what they can do. A specification shows what its authors chose, and not that it works best.
- Brinch Hansen 1970, *The Nucleus of a Multiprogramming System*. Levin et al. 1975, *Policy/Mechanism Separation in Hydra*.
  Liedtke 1995, *On Micro-Kernel Construction*.
- Dennis and Van Horn 1966, *Programming Semantics for Multiprogrammed Computations*. Lampson 1973, *A Note on the Confinement
  Problem*. Saltzer and Schroeder 1975, *The Protection of Information in Computer Systems*. Hoare 1981, *The Emperor's Old
  Clothes*. Miller 2006, *Robust Composition*.
- The OpenTelemetry specification and its conventions for generative AI, which were still marked as in development in November 2026.

## A shared core, and its layers

- Beck 2019, *On the Hourglass Model* (a theorem, under its formal model).
- Akhshabi and Dovrolis 2011, *The Evolution of Layered Protocol Stacks Leads to an Hourglass-Shaped Architecture*, and
  Friedlander et al. 2015, *Evolution of Bow-Tie Architectures in Biology* (simulations). Sabrin and Dovrolis 2017, *The
  Hourglass Effect in Hierarchical Dependency Networks* (measured on real networks, structure only).
- Carlson and Doyle 2002, *Complexity and Robustness*. Csete and Doyle 2002, *Reverse Engineering of Biological Complexity*. Doyle
  et al. 2005, *The "Robust Yet Fragile" Nature of the Internet*. Chiang, Low, Calderbank and Doyle 2007, *Layering as Optimization
  Decomposition*. Alderson and Doyle 2010, *Contrasting Views of Complexity*. Doyle and Csete 2011, *Architecture, Constraints,
  and Behavior*. Nakahira et al. 2021, *Diversity-Enabled Sweet Spots in Layered Architectures*. Matni, Ames and Doyle 2024,
  *Towards a Theory of Control Architecture*.

## Failure, and getting stronger for it

- Ashby 1956, *An Introduction to Cybernetics*. Holling 1973, *Resilience and Stability of Ecological Systems*. Kitano 2007,
  *Towards a Theory of Biological Robustness*. Woods 2015, *Four Concepts for Resilience*. Cook 1998, *How Complex Systems Fail*.
- Taleb and Douady 2013, *Mathematical Definition, Mapping, and Detection of (Anti)Fragility*. Hole 2016, *Anti-fragile ICT
  Systems*. Monperrus 2017, *Principles of Antifragile Software*. Basiri et al. 2016, *Chaos Engineering*. The software side is
  cases and toy models, by its authors' own account.
- Armstrong 2003, *Making Reliable Distributed Systems in the Presence of Software Errors*. Bainbridge 1983, *Ironies of
  Automation*. Smith 1980, *The Contract Net Protocol*. Sculley et al. 2015, *Hidden Technical Debt in Machine Learning Systems*.

## Input that cannot be trusted

- Sassaman, Patterson, Bratus and Shubina 2011, *The Halting Problems of Network Stack Insecurity*. Sassaman, Patterson, Bratus and
  Locasto 2013, *Security Applications of Formal Language Theory*. Momot, Bratus, Hallberg and Patterson 2016, *The Seven Turrets of
  Babel*. Bratus et al. 2017, *Curing the Vulnerable Parser*. They argue and construct; their authors offer no formal proof of the
  patterns.

## Components that models read and wire

`model-readable.md` gives each measured result with its setup. The main ones:

- Wiring several tools: TaskBench (Shen et al. 2024), FlowBench (Xiao et al. 2024), ControlLLM (Liu et al. 2024), NESTFUL (Basu et
  al. 2025), COVENANT (Wang, Zheng and Wei 2026).
- Names and descriptions: RoTBench (Ye et al. 2024), OpaqueToolsBench (Hallinan et al. 2026), Hsieh et al. 2023, Faghih et al. 2025.
- The cost of answering inside a structure: Structure Tax (Kumar et al. 2026), *Capacity, Not Format* (Fan 2026).
- Single tools: SWE-agent (Yang et al. 2024), and the tool-writing guides of Anthropic and OpenAI, which are vendor guidance.

The mathematics behind nesting and loops is listed where it is used, in `nesting-and-loops.md` of the `composing-flows` skill.

## The real cases

matrix, ix, recon and matra are components of the people who make this kit, and slick is the kit's own crate. The weak and strong
code in the letter pages is shortened from them, or from builds Claude made, and is called a sketch where it is one. They show
that these things happen. They do not show how often.

## What nobody we read has settled

- How to estimate which decisions will change, or to test a boundary before there is code. So ask the person, and write the
  estimate down where a later change can prove it wrong.
- How fine to cut ports, or whether checking a boundary automatically keeps it over the years.
- How to measure extensibility or antifragility in software. So name your own measure in the claim.
- Whether wiring a component from configuration beats wiring it in code. We do it because the choice can then be read and checked.
- Whether a clearer structure makes a system easier for a model to change.
- Stasis, drag and opacity as one cycle. That framing is ours.
