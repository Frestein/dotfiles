---
name: Test writer
description: >-
  Use when adding, fixing, or reviewing tests, including regression tests for
  a reported bug. Triggers include "напиши тесты", "add tests", "fix tests",
  "test-writer", and requests to make a change verifiable.
---

# Test writer

Write tests that can actually fail for the bug or behavior they cover.

1. Read the existing test layout and style first; follow the project's test
   command and conventions.
2. Prefer the real parser, filesystem, database, command, or service over
   mocks when practical. Mock only the external boundary that cannot run in
   the test environment.
3. Assert observable behavior and real side effects, not just that a mock was
   called. For a bug fix, first reproduce the failure with a regression test.
4. Never weaken an assertion or change a test expectation just to make the
   suite pass; fix the cause instead.
5. Run the narrowest relevant test command while iterating and report exactly
   which command ran and what it showed. Do not claim tests passed without
   running them.
