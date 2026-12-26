# Task <id>: <title>
Role: <frontend|backend|uxd|a11y|improver>   Model: <auto | named model for hard work>
Goal: <one sentence, an observable outcome>
Time cap: <minutes; covers all passes + verifier, usually 60-90>
Shared brief: <factory/tasks/<FEATURE>-BRIEF.md if this is one phase of a bigger feature, else "none">

Done when (numbered, each one checkable; the worker copies these into its checklist; at most 6):
  1. <behaviour a test or a page check can show>
  2. ...

Context files to read: <paths only: the files to change, the files whose API they use, one similar existing feature to copy patterns from>
Allowed to change: <paths>
Must not touch: <paths: migrations of other tasks, infra, secrets, unrelated features>
Acceptance: <extra commands that must pass; CI and the task's E2E specs are always run by the verifier>
Out of scope: <list, so the worker does not wander>
Facts: <every number, price, name, date or legal fact the copy needs, from the owner; "none: use no numbers" if there are none>
