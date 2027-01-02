The check reads a flow and runs nothing. It refuses:

- a step that needs what nothing before it gives,
- a promise that no step keeps, or a flow that promises nothing,
- a condition the flow never listed,
- a flow that asks for something none of its steps needs,
- two steps with one name,
- a part nobody has,
- a Loop of no rounds,
- a Last or an All over more than one name,
- a flow that contains itself, or contains one that doesn't pass.

It says what is wrong, where, and what would put it right, in words that a model can act on as well.

**Try:** Pick a mistake. Say what you would change, then press "Mend it".

::figure Refusals

Each refusal has a short code that stays the same, for programs, and a sentence, for people and models. Mistakes come together where they can. A doubled name or an unknown part is reported first, and the wiring is read once that is mended.

What the check can't see is whether a part does what its manifest says, or whether the work is any good. For that you need a test, a monitor, or a reader.
