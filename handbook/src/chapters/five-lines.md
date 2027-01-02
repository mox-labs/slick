Your team has more issues than anyone wants to read. What people would like is a digest, five lines every Monday: what is open, and what has been forgotten.

You ask a model for a script. It gets the issues, picks the open ones, picks the forgotten ones, and writes the five lines. It works.

Then the requests start.

**Try:** Ask for the next digest. Then the one after that. Then find a bug.

::figure OneScript

Each script was quick to write. None was quick to trust. Someone has to read it, try it, and open it again when it breaks, and what they learned from the first one doesn't carry over to the second.

Most of the work in the three is the same. If that work existed once, already tried, a new request would only have to say how the pieces go together. Anything still missing could be written then, and kept.

slick starts from that thought. It is a kit for building software out of parts that exist.

So what does a part have to be like, to be used again by someone who didn't write it?

## The same part, a different question

Take the piece that picks issues. It was written again for each script because the question was baked into it. Pull the question out and leave it beside the code.

**Try:** Change the question. Watch what moves.

::figure OneQuery

The code stayed put. You changed one line next to it, and different rows came out.

A piece of work like this, which a program can run by itself, is a [[component]]. What you set for one use of it is its [[config]]. Using a component in slick means writing a config: it says which component, and what you want from it this time.

When every new wish means opening the code, people open it less and less, and after a while they stop wishing. That hardening has a name, **stasis**. Software that is **adaptable** resists it, because the things likely to change sit outside the code.

A part you can adjust still has to work next to other parts, and someone else wrote those.
