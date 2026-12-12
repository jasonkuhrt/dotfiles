---
name: readme
description: Write or review a package README that teaches its public API through small, runnable examples.
---

# Package README

Title the README after the package. Give each use case its own heading. Start with a caller’s task and the smallest example that shows a useful result. Build on it one idea at a time. Keep the words that explain why someone would use each step. Leave design exploration in the working notes.

Make each example runnable from the package’s public imports. Check the snippets as printed, including the results and any types they teach. Use an existing runner when available. Otherwise verify them locally. Adding CI tooling is a separate decision.

- **Bad.** A guide titled after an unsubscribe story imports a local prototype. The package tests exercise different code.
- **Good.** The Model README starts with one record, adds a relation, then shows what a reader gets. Each example runs as printed.
