slick runs nothing. It decides what may happen next, and somebody else makes it happen. Here is the whole conversation between the two, for one short flow.

**Try:** Go through it line by line. Then let the model go quiet.

::figure Conversation

Once the run has started, every call is there. `next` asks what is due. `complete` hands over what came back. There is also `choose`, for a judge that picks one of the things it was handed. `retry` and `skip` are for when nothing did. Since slick only ever answers questions, it can sit inside any program, in any of its three languages.

| | Decides | Doesn't |
|---|---|---|
| slick | Whether a flow fits together, which step can start, what goes on the record | Run anything, or keep time |
| The program that runs it, the [[host]] | When to stop waiting, whether to try again, what runs side by side | Change the record |
| The parts | How the work is done, and what came of it | Say what it means for the flow |
| The channel | Nothing. It keeps what was said, in order | Forget |
| You | What should hold at the end, and what counts as good enough | |

::why runs-nothing

## More than one machine

Channels work inside one program today. Nothing carries one from a machine to another yet. When something does, it will have to take care of four things that come for free in one place: a piece of work is started by one machine only, one machine at a time moves a run on, how a step ended is written down once, and each result goes on the channel once.

That is work for the program underneath, and not for the language. A flow written today wouldn't change.
