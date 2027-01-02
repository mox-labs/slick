Side by side. Each branch is a short list of steps.

**Try:** Have four writers. Let one fail. Then make ben wait for ann.

::figure SideBySide

Every branch starts from what was there before the Parallel, and can't see its neighbours. When all of them have ended, what they made is there for the next step. One branch failing doesn't stop the others.

Branches that can't see each other are what you want for a second opinion. If ben should answer ann, that step has to come later, or in the next round.

A Parallel says what *may* happen at the same time. Whether it does is up to the program that runs the flow. The TypeScript and Python ones start all due steps together, which helps when the parts spend their time waiting. The Rust one takes them one at a time, and the result is the same, because nothing in one branch could have depended on another.

::why blind

What branches can't do is learn from each other. For that, somebody has to go again.
