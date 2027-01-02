Every step has a before and an after. What it needs is its [[precondition]]. What it gives is its [[outcome]]. In a flow they are written as `requires` and `provides`.

One step's outcome is another step's precondition. That is all that connects two steps. Neither names the other.

Now lay some steps on a table in any order. If each says what it needs and what it gives, can you work out which goes first?

**Try:** Shuffle the release a few times. Then go through the other four, and say what is wrong before you have it worked out.

::figure Shuffle

The conditions know the order. They also know something that a list from top to bottom hides, which is what could happen at the same time.

"It needs this" and "it starts after this" say the same thing here, as long as "after" means after it worked. Cleaning up is the exception, because you want that even when the work failed. Then the thing to wait for is another one, `deploy-ended` instead of `deployed`.

"Which draft?" is the most useful of the five. Two steps give a `draft`, and a third needs "a draft". Which one? A list hides that question, and the conditions bring it up. When the third should have both, as a judge does, sharing the name is right. When it should have one in particular, the way out is a better name.

::why no-if

*The figure works the order out by itself. slick doesn't.* It reads steps in the order you wrote them, and that is settled for this version. What slick takes from the conditions is the next chapter: whether the order you wrote can work.
