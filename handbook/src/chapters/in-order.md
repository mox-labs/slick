The plainest way to hold steps together is to write them in order.

**Try:** Make `rows` fail. Which steps still run?

::figure InOrder

The digest needs rows, so without them it is passed over. The log needs nothing, and it runs anyway. A failure travels along what steps need, and no further.

The order is the one you wrote, even for steps that don't need each other. If two things could happen at the same time, you say so, with a Parallel.

slick could work out an order from the conditions, and [there is a figure that does](#before-and-after). The written order stays all the same. It settles which draft is the newest, and it can be read from top to bottom by someone who has never seen the flow.

::why written

But a list makes everybody wait for everybody.
