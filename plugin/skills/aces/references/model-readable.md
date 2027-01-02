# Components a model reads and wires

What has been measured about language models choosing, filling and wiring tools, and what it suggests for a component
whose contract a model reads. Open it when a model will select, call or compose the component, when writing the names
and descriptions in a contract, or when a model will write manifests or configuration.

Three limits go with every number here. Most come from the authors' own benchmarks, and we have not reproduced them.
Several are preprints of 2026. And nearly all of them measure tool calling and workflows, not declared contracts such as
a manifest, so the step from a tool to a component is our inference. Each section ends with what we take from it.

## 1. Models choose single tools well and wire them badly

It is natural to worry about whether a model will pick the right component. That is the easy part. On TaskBench (Shen et
al. 2024) GPT-4 reproduced the whole graph of tools exactly in 96.16% of tasks with one tool, 39.31% with six and 25.00%
with eight. Scores on the links ran about 20% below scores on the tools, and a wrong dependency was the most common
failure. In COVENANT (Wang, Zheng and Wei 2026), going from 2 to 10 branch points took GLM-5.1 from 80% to 25% agreement
with the intended workflow, on 20 cases a level. NESTFUL (Basu et al. 2025) also reports sharp drops once calls nest two
deep or two outputs join into one input.

The typical mistakes are about wiring: a wrong dependency, an output that never reaches the next input, a missing step
between, a tool made up when the model is unsure (also seen by Song et al. 2025, Wu et al. 2024 and Xiao et al. 2024).

**What we take from it.** Which output feeds which input is the thing a design should not leave to the model.

## 2. Let structure own the wiring, and check it before running

When a model has to work out the connections, the alternative is to derive them from what each part declares, and check
the result. Several studies point that way, none of them by testing typing alone.

| Study | What was compared | Result |
|---|---|---|
| ControlLLM (Liu et al. 2024) | planning on a graph typed by resource, against four other systems, on about 100 of the authors' instructions | made-up arguments 0.02 against up to 0.49; success with more than three APIs 0.81 against 0.00 to 0.33 |
| COVENANT (2026) | a workflow compiled into a graph that a controller walks, over 3,000 paired runs in which 120 cases recur | task success 43.20% to 73.10%; checking beforehand refused all 600 corrupted graphs and passed all 120 valid ones |
| Lean4Agent (Wang et al. 2026) | workflows that pass checks of structure and types, against those that fail | 11.94% more accurate on average; mending what the check found added 10 to 21 points on the mended ones |
| LLMCompiler (Kim et al. 2023) | where failures arose once the calls were planned as a graph | 8% from the plan, the rest from running the tools and combining results |
| SWE-agent (Yang et al. 2024) | GPT-4 Turbo on SWE-bench Lite, only the interface changed | an edit applied only if it lints, 15.0% to 18.0% solved; an interface made for the agent against a plain shell, 18.0% to 11.0% |

The limit is as plain. Forcing output into a schema removes errors of structure and leaves errors of meaning (Chavan
2026). When the authors of PluginEval (Xu et al. 2026) left out the step that checks content while building their
benchmark, 78% of what came through was wrong, though every call fitted its schema and would run. That figure is about
building a benchmark, and not about models at work.

**What we take from it.** Let a composer derive the wiring from what each component requires and provides, check it, and
hand the host something it can run. The check is of structure only, so its verdict says what it covered, and behaviour
is observed separately (`../../composing-flows/references/nesting-and-loops.md` §4, `observability.md`).

## 3. Names first, then short descriptions

**Names.** A familiar or generic name is tempting, and names carry much of what a model goes by. When names were
disturbed and descriptions left alone, tool names mattered far more than parameter names (RoTBench, Ye et al. 2024).
With function names hidden, parameter names alone still gave 0.82 accuracy. With every parameter name and description
removed as well, and the function's own description kept, agents called the tools with no arguments at all, and the
score was 0.00 (Hallinan et al. 2026). Generic names such as Model and Action also mislead retrieval that does not know
about scope in a mixed codebase (Blinn et al. 2024).

**Descriptions still pay, up to a length.** Taking them away cost GPT-4-Turbo 10.5 points of F1 in calling tools
(FlowBench, Xiao et al. 2024). Documentation made tools the model had never seen usable without examples (F1 0.45 with
gpt-3.5-turbo, against at most 0.19 for a few examples without it). The gain peaked near 600 words and then fell (Hsieh
et al. 2023).

Longer is not simply better. Hasan et al. (2026) enriched the descriptions of MCP tools. Success rose by a median of
5.85 points, the work took 67.46% more steps, and 16.67% of the configurations got worse. In five pairs of domain and
model that they picked by hand, compact descriptions did as well statistically, and dropping the examples cost nothing
significant. They also found at least one defect in 97.1% of 856 descriptions, by a rubric that three models applied and
that was validated against people.

**What one should say.** Guo et al. (2026, a preprint) rewrote descriptions meant for human readers to state scope,
limits on parameters, what the output means and what the tool depends on. The originals covered each of these in under
12% of cases, and the rewriting paid most once there were more than 150 tools to choose from. Anthropic's guidance is to
describe a tool as to a new hire. OpenAI's is to ask whether someone given only the definition could call it correctly.
Both are advice from practice, without a measurement.

**A description moves the choice and proves nothing.** Given two tools that did the same thing, editing only the
description raised one's use more than sevenfold with an assertive phrase and more than elevenfold with several edits
together (Faghih et al. 2025, on the live and simple cases of the BFCL benchmark, GPT-4.1 and Qwen2.5-7B). Other edits
did much less.

**What we take from it.** A type URL or a field name should mean its thing and not borrow a familiar name for another
meaning, and a different meaning gets a different type URL (`extensions.md`). A good description is short and states
purpose, inputs, outputs and prerequisites. And since wording moves the choice, a description that comes from a catalog
is untrusted input.

## 4. State the parameter rules

An author knows the format an argument needs and forgets to say so. Patel et al. (2025) found filling in parameters to
be the bottleneck when a model learns an API from demonstrations. Adding one missing rule to the agent's guidelines,
that an order id starts with `#`, raised success from 10% to 49%. They recommend better error messages too, and did not
test them. In ToolHop (Ye et al. 2025) replacing detailed feedback from the tool with bare hints cut correct answers by
20.66%.

The advice on single tools goes the same way. Write an error as a specific correction and not a code or a traceback
(Anthropic). Return the errors a model can fix inside the result, and keep protocol errors apart (the MCP
specification). Change an argument so that the usual mistake cannot be written, as Anthropic did by requiring absolute
paths. Use enums and structure so that an invalid state cannot be expressed (OpenAI). Apart from the specification, this
is vendors' advice from practice.

**What we take from it.** The rule a caller must follow belongs in the contract, where the caller reads it. The evidence
that stating it helps comes from guidelines and not from error messages. An error that says what to do is still worth
having.

## 5. Let a model reason before it fills a structure

Asking for the structured answer straight away looks efficient. It can cost the model its reasoning.

| Study | Setting | Result |
|---|---|---|
| Kumar et al. 2026 | GPT-4o, an XML schema with the answer first | 95.60% down to 56.86%; with the reasoning first, as good as free text or better |
| Fan 2026 | Claude Haiku, heavier and heavier schemas | 90.3% down to 55.3% at 1,774 characters of schema |
| Fan 2026 | GPT-4o-mini, forced function calling | 60% down to 10% |
| Le 2026 | only the wording of the schema's keys changed, under constrained decoding | from 7.81 points better to 17.80 worse, by model and task |

This does not contradict §2. Structure helps on what crosses between components, and costs when it is laid on the
model's thinking.

**What we take from it.** When a model writes a manifest, a configuration or any typed artifact, let it reason first and
fill the structure after, in later fields or a second pass, and then validate the result. Key names in a schema that a
model fills act as instructions, so they deserve the care a description gets.

## 6. Interfaces change, and models lag

A rename looks harmless when the changelog explains it. A model may go on using the name it was trained on. Liao et al.
(2026) had models write MCP servers from documentation. For familiar APIs the models followed a documented rename less
than 20% of the time. Withholding the documentation helped there (21 points on GitHub's API, with GPT-5.2) and hurt on
unfamiliar APIs (20 to 25 points). Another benchmark points the other way: how far a schema had drifted did not change
how often models made things up, and stale names were about 1% of outputs (M. Hasan 2026).

Current documentation in front of the model is how it keeps up. With the right page supplied, GPT-4's accuracy on
Hugging Face APIs went from 19.80% to 85.07%, and made-up calls from 37.16% to 10.62%. A poor retriever could do worse
than none (Patil et al. 2023, who also argue that documents change faster than models are retrained).

**What we take from it.** A rename can cost a model more than it costs a person. So a change that renames or retypes
ships under a new type URL with the old one kept (`extensions.md`, `interface.md`), and the current description travels
with the contract the caller is handed.

## 7. Questions to ask of a design

The ids are the ones `review.md` uses.

- Is every link in a composition derived from declared requirements and provisions and checked before running, or is it
  left for a model to infer?
- Does the check's verdict say that it is structural, with behaviour observed separately?
- **TM3. Names mean their thing.** Does any type URL, operation or field reuse a familiar name for a different meaning,
  or carry a generic one (Model, Action, data) where a specific one exists?
- **TM4. Description content.** Does each description state purpose, inputs, outputs and prerequisites in the fewest
  words that do, and could someone given only the definition call it correctly?
- Does anything decide trust from a description, as opposed to choosing by it?
- **TM6. Parameter rules stated.** Is every format, range and convention a caller must follow in the contract, and is
  the common mistake made impossible to write where it can be?
- Does each error name what was wrong and what to do, and reach the caller that can fix it?
- Where a model writes a manifest or configuration, does it reason before filling the structure, and is the result
  validated?
- Does a rename or retype ship under a new type URL, with its current description and the old one kept?
- Are the components offered at one step few and clearly distinct, with the rest found on demand? Anthropic and OpenAI
  both advise this. The thresholds that have been measured come from narrow setups, so we give none.
