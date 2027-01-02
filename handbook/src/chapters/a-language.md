Yes, a small one, and it comes inside a toolkit.

What you write in a flow has a grammar: steps in order, and three combinators. It has rules for what counts as a valid flow, which the check applies. And it has a fixed meaning: for any valid flow and any answers from the parts, it is settled what happens next. Grammar, validity and meaning are what make a language.

**Try:** Build a flow from the grammar. Every button is one rule.

::figure Grammar

It is a language for one thing, putting parts together. It has no arithmetic, and it can't look inside the data. There is no "if": what would be an "if" is a part that gives something or doesn't, and a step that waits for it. Every run of a flow comes to an end, as long as its parts do and nobody tries again for ever. A general language could promise none of that. SQL is a fair comparison: small, made for one job, checked before it runs, and used from inside other languages.

| | What it is | Who uses it |
|---|---|---|
| The language | Flows: steps, Parallel, Loop, Integrate, and the names they need and give | Whoever composes, a person or a model |
| The contract | Manifests, and what goes in and out of a component | Whoever builds a part |
| The kernel | The check, and which step is due next. Written once, in Rust | Programs, through Rust, Python or TypeScript |
| The registries | Finding a part by description, and building it by type | Composers, and the program that runs the flow |
| The host | The loop that calls the parts, tries again, and waits for people | Whoever runs flows |

slick is the name of the whole kit, the Semantic LLM-Interpretable Component Kit. The language is its heart, since every other piece is there so that something written in it can be found, checked and run.

::why little
