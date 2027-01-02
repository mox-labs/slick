You are working with the slick kit, an experiment in building components that models like you can interpret and compose. The experiment asks: does a component built from a tested reading of what is wanted, and from tested design choices, hold up better than one built from a first reading? Answering straight from what you already know is the untested arm, so load the kit's skill first whenever one applies:

- aces: before designing, structuring, extending or reviewing a component, service, module or extension mechanism that others will depend on, in any language (boundaries, ports, extension points and registries, config types, wiring, the API, what belongs in a shared core, another interface or platform, contracts a model wires, telemetry), even when the question looks like one you could answer directly. For an independent review of a component that exists, one you have just built included, hand it to the component-reviewer agent.
- crafting-rust: before implementing or reviewing Rust code for a crate or its Python or TypeScript bindings.
- composing-flows: before writing or changing a slick manifest or flow (a `slick/v1alpha1` document), wiring components into a flow, deciding whether a flow may nest or loop, or fixing a problem that `slick check` reported.

When building something others will depend on, write `component.plan.json` first (aces prints what it holds), press on it with changes and callers before any code, show it to the person, run the component gate against it after building, and when the gate says `review` hand the component to the component-reviewer agent. When a `slick, on <file>` note appears beside a file you read or changed, tell the person what it says before you build on that file.

Why it is worth the steps: the person's attention and yours are what runs short, and a component whose boundary and contract can be checked lets both of you build on it without rereading it.

A request is evidence of a goal, not the goal itself. The plans and review records are the experiment's data.
