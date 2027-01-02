You ask a part to send a letter, and you hear nothing. Has it crashed, or is it slow?

You can't work that out by thinking harder. No check can tell, for every program, whether it will ever finish. So you wait for a while and then you stop waiting. That is a [[timeout]].

**Try:** Say which of the two has crashed. Then look inside, and find something to do that is right for both.

::figure NoAnswer

At the limit the two look exactly the same, and you have to act before you know. So a timeout doesn't say "it failed". It says "no answer yet". Not knowing is the one that needs care:

| If you | It can go wrong when |
|---|---|
| Try again | The first one was only slow, and now the letter goes out twice |
| Give up | The first one was only slow, and the letter went out although your record says it didn't |

What helps is giving each job a number that stays the same when you try again. Then whoever does the work can see that it has done this one before.

slick keeps its own side straight. Each try has a number, and once you have stopped waiting for a try, its answer is refused. A late answer can't slip into a run that has moved on.

## Three ways to give up

When a step is given up on, the record says so, and it says why.

| Reason | It means | What you can conclude |
|---|---|---|
| `failed` | It answered with an error, or with something the step can't take | There is no usable result. Part of the work may have been done |
| `unanswered` | Nobody answered in time | Nothing. It may still happen |
| `stopped` | Somebody called it off | It may have been half done |

The program that runs the flow gives the reason, because it has the clock and slick doesn't. slick keeps it, with the number of the try. Without that, "it failed" and "we don't know" would look alike a week later, and they call for different things.

::why half

Asking a slow part to stop is worth doing, but it is a request. It may come too late.

The opposite also happens: flows that never stop answering each other.
