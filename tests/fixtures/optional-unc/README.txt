Optional UNC fixture (manual / lab only)

Sapwood validation may use a UNC scan root such as \\localhost\C$\... when a test share
or administrative share is available. This repository does not ship a UNC tree under tests/fixtures/
because CI agents typically lack stable UNC targets.

When preparing a UNC fixture locally:
  1. Create a share pointing at a copy of tests/fixtures/standard-tree/tree (or large-tree/tree).
  2. Record the UNC path and expected logical total from the sibling expected-logical.json.
  3. Skip UNC-dependent checks in CI with Pester -Pending when the path is unreachable.
