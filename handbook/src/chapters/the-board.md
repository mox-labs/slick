In a script, each piece calls the next. These steps don't know about each other at all. Each one is handed what it requires from a shared board, does its work, and what comes back is pinned up for the others.

**Try:** Go through the run. Then make one query fail. Will there still be a digest?

::figure RunIt

Something pinned to the board is a [[frame]], and the board is the [[Construct]]. Frames are only added, never changed or taken down, so after the run you can still see what each step made.

slick works out which step is due and which frames it is handed. It runs nothing. The program that builds the components and runs them is called the [[host]], and it is the host that decides whether a failed step gets another try.

With both queries down there were no rows, so the digest was passed over. A step never runs on data that isn't there.

With one query down there were rows. So you got your five lines, made from half of what you asked for, and nothing in them said so.
