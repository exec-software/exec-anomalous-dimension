<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# How we build experiments

An experiment is work whose outcome we do not already know. The point of this
page is that the result stays trustworthy afterwards, including when it is
disappointing.

## Pre-register

Before running it, write down the question, the arms, the measurement, and the
bar that counts as success. A bar chosen after seeing the numbers is not a bar.
Where an experiment has stages, state each stage's gate before starting.

Say in advance what would falsify the idea. An experiment that cannot fail is
not measuring anything.

## Tripwires before time

Catch the problem before the hours go in, not after. Put the cheap check
first: a tripwire that fails loudly, an instrumented self-check, a small probe
run against the real thing. Prefer a harness you can iterate in live over a
one-shot batch script, because the second question always arrives.

## Verify the artifact, not the source

The dominant failure across this stack is not a wrong idea. It is *"supported
in code" mistaken for "present in the running system"*. Code can be written,
reviewed, merged, and still never reached: a function that nothing calls, a
command the dispatch never routes to, a feature flag the build strips.

So verify by **calling the thing you built** and reading what it prints. State
what you ran and what came back. If you did not exercise a path, say so rather
than implying you did.

Check the exit code of the thing you ran, not of a pipe you ran it through.

## Scoring

Never score on training data, and know which split a number came from before
quoting it. A held-out number that silently includes the training cut is worse
than no number, because it is believed.

Convert ratios back into physical quantities before concluding: a 1.6×
improvement that cost 16× the memory is a different decision than the ratio
alone suggests.

## Report it faithfully

Write down what happened, not what was hoped. A null is a result and belongs in
the record with the same care as a win; a retracted win belongs there marked as
retracted, with the reason. The next person's time is the thing being protected.
