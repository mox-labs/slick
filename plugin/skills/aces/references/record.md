# Recording a judgment

A review or a design ends in judgments, and the next person to open the component, or Claude in a later session, will want to
know which to trust. A verdict on its own cannot tell them. So each judgment is one row, with the evidence it rests on, and a
reader who doubts it can check that row without redoing the rest.

## The row

| claim | test | verdict | named weakness or measure | evidence |
|---|---|---|---|---|

- **claim**: the thing being judged, in the four-part form where it is a quality (which component, what it keeps and for whom,
  against which changes, by what measure), or the design choice in a sentence.
- **test**: the question that was asked, by its page and number where it has one, as in `boundary.md test 4`.
- **verdict**: one of
  - *holds*;
  - *fails*;
  - *holds with a named weakness*;
  - *needs an experiment*: argument cannot settle it; name the experiment;
  - *insufficient*: something the test needs is missing, such as a design fact nobody wrote down; name it, and never count it
    as a hold;
  - *not applicable*, with its reason.
- **named weakness or measure**: the weakness, or the measure and its value, or the experiment that would produce it.
- **evidence**, with how it was come by: *observed* (read or run now: a file and line, a command and its output); *reported* (a
  document or record with its date, not looked at again); *inferred* (from named things of the first two kinds); *hypothesis*
  (not checked, with the cheapest check named). That something is absent counts as observed only when the search for it is
  recorded. What could not be found is left missing. Filled in from inference, it reads exactly like a finding.

## How sure these pages are

The pages say in words how far a statement goes, because a rule one author argued and a result someone measured deserve
different weight in a close call:

- **A named work** (Parnas 1972) means that author argues or reports it. Most design rules here stand on argument and
  experience, often one author's, and very few on a controlled study.
- **A measured result** comes with its setup. It is true of that setup first.
- **Our practice** is a device of this kit that has not been tested against outcomes.
- ***Common practice*** is standard in the field and was written from general knowledge, without checking a source.
- ***Our reading*** is an inference drawn from several works. None of them says it.

A verdict that rests on one of the last three says so in its row. `sources.md` lists the works.
