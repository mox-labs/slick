Both queries give `QueryRows`. slick compares names and never looks inside, so to slick they gave the same thing. That one set is the open issues and the other the forgotten ones is true in this flow only, and nobody has written it down.

Write it down.

**Try:** Let the digest wait for both facts, with one query still failing. Then see what happens when the digest is in the wrong place.

::figure BothFacts

`open-issues-selected` is a [[condition]]: a name for something that holds at some point in a flow. The query component doesn't mention it, because it can't know what you are using it for. The step says it, in one line beside its config: `provides: [open-issues-selected]`. When that step finishes, slick adds the condition to the board, and the rows go with it. If the step fails, slick adds nothing. The component doesn't add it, and doesn't have to know about it.

Types say what a thing is. Conditions say what it means here. In the figures a flag marks a condition, which the flow states, and any other shape is a type, which a part gives. That is how one query can be used twice in a flow without its two answers being confused. And where the type already says enough, as the snapshot's does, you leave conditions out.

The digest now either has both halves or isn't written. And the check can see more. With the digest between the two queries it used to pass, since there were rows by then. Now it is refused.

Conditions get [a whole part of this book](#what-a-condition-is).

That holds for the failures you tried.

## Sixteen Mondays

Four steps, and each of them works or fails. That makes sixteen ways Monday can go.

**Try:** Look for a Monday where the digest is missing and nothing is to blame.

::figure Sixteen

There isn't one. Either the digest is there, or a step that failed explains why it isn't.

Trying all sixteen settles it for this flow. For every flow that passes the check, it has been proved: a run comes to an end, provided the host doesn't retry for ever, and if something the flow promised is missing, some step that failed, or wrote less than it said it would, accounts for it.

The proof is checked by a computer, in a language called Lean, and it is about a model of slick. The code that runs is called the [[kernel]]. It is tested against that model on thousands of random flows, which is good evidence and is not a proof.

Look at what is being promised, though. The last condition in this flow is `digest-written`. It means the step finished. The five lines may still be dull, or wrong.
