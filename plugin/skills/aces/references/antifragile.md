# Antifragile: the system is better for the change

Contents: the idea · three ways a change can go · what has to be kept, and where · one component followed through its changes ·
what this does not claim · tests

The research behind this page, and its limits, are in `stress-and-decay.md` §4.

## The idea

Something fragile is harmed by a shock. Something robust comes through as it was. Antifragile is the word for what comes out better.
For a component the shocks are ordinary: another interface, a provider that lacks something, a bug. ACES does
not make a component antifragile by itself. It supplies two things that come first. What goes wrong stays in one part, and finding out
why is cheap. The gain comes only when what the change taught is kept. Monperrus (2017) and Hole (2016), both following Taleb,
say this of software: a mechanism that only tolerates faults gains nothing from more of them, and one that learns from them
improves the system. Applying it to one component is our own step.

## Three ways a change can go

| A new interface or platform arrives | Generated again | Adaptable, and no more | Antifragile |
|---|---|---|---|
| The work | write it all again | write one adapter | write one adapter |
| To check again | everything | the adapter | the adapter |
| What is left behind | nothing | the adapter | the adapter, and something every interface gains |
| The next one | the same risk | the same cost | fewer ways to get it wrong |

The first column is fragile for a reason that is easy to miss. Each generation is a fresh draw, and nothing in the work
itself holds what was learned on the way, so the next generation is free to make the same
mistake, and reads just as well when it does.

## What has to be kept, and where

A lesson that stays in the conversation is lost when the conversation ends. It lasts when the work itself runs into it, so that
nobody has to judge, in the middle of something else, whether an old piece of advice applies.

| What the change taught | Where it lasts |
|---|---|
| a provider may lack this | an ability each adapter states, and one decision about its absence |
| this must always hold | one more case in the tests that every adapter passes |
| a rule had got into an edge | the rule in the core, and an import check that would catch it next time |
| the new interface needed something the API did not have | the API, where every other interface gets it |
| this component needs something it never said | its manifest, which slick checks before anything runs |
| why the obvious way is wrong | the port's text, in a sentence, where the next author will read it |

Often there is nothing to keep. An adapter that went in without a surprise has shown that the boundary was right, and
inventing a lesson for it only adds weight.

## One component, followed through its changes

matra, a component of ours, reads text and measures it, from Rust, from Python and from a command line. This is its real history.

1. The Python command line had its own way of finding passive sentences, and got it wrong. That was fixed.
   **The bug was gone, and what allowed it was not.**
2. The same kind of bug came back. That command line was still a second implementation, and it had
   drifted: it took only `.md` as markdown and ignored a setting the Rust one honoured. This time the second implementation was removed. Both
   commands now start the same code. **That mistake can no longer be made there.**
3. Later the library, the Python module and the command line were each found deciding things the others did not. The decisions moved
   into the library, and one file of cases is now run through all three.
   **Whatever one of them learns, the others are held to.**
4. Those cases then found something nobody had been looking for. A summary's scores changed in their last
   digit from run to run, because a sum was taken in an order that varied. It was fixed for every interface at once.

Step 1 is robust: the system was as good as before. Steps 2 and 3 left it better, and step 4 is the
gain, a fault found by what an earlier fault had left behind. Nobody measured whether the next interface became cheaper to add.

## What this does not claim

- A design is not antifragile as it stands. At best it is robust, and ready to learn.
- It is a claim about one kind of change. matra gained from interfaces that drifted, which says nothing of a wrong model.
- Antifragile parts do not add up to an antifragile system. We found no work that shows they would.
- Hole says there is no general measure of it for software, and we found none.

## Tests

These are our own practice. The last has not yet been run on anything of ours.

- After a change that went wrong, what would now stop it happening again? It should be a check, a port or a rule that can be
  pointed to, and not a memory.
- Undo the fix and keep the rest. Does anything fail?
- Add three interfaces in turn, and count what must be written and what must be checked again. Is the third cheaper than the
  first? If not, call the component adaptable and leave the larger word.
