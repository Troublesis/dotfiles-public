---
name: snippet-box
description: Create, update or look up snippets and how-to docs in the user's self-hosted Snippet Box via the `snippet-box` MCP (mcp__snippet-box__*). Use whenever the user says "snippet", "snip", "save this to snippet box", "write a doc/note into the MCP", "update the snippet", or asks to record a procedure, guide, cheat sheet or command into Snippet Box. Encodes which field holds what - documents go in Snippet documentation (docs) with language `doc`; only real code goes in the Code area.
---

# Snippet Box

Self-hosted Snippet Box, reached only through the `snippet-box` MCP. The tools are
deferred: load them first with
`ToolSearch select:mcp__snippet-box__search_snippets,mcp__snippet-box__create_snippet,mcp__snippet-box__update_snippet,mcp__snippet-box__get_snippet`.

## Field map (MCP parameter -> Snippet Box UI area)

| MCP parameter | UI area | Holds |
|---|---|---|
| `title` | Title | Short, searchable name |
| `description` | Description | One line: what it is / when to use it |
| `language` | Language | `doc` for documents; otherwise the real language (`bash`, `python`, ...) |
| `code` | **Code** (code area) | Executable/copyable code only. Empty string `""` for documents |
| `docs` | **Snippet documentation** | Markdown prose: guides, steps, notes, tables |
| `tags` | Tags | Extra labels, lowercased and de-duplicated |
| `is_pinned` | Pinned | Optional |

Read-only fields returned by `get_snippet`: `id`, `createdAt`, `updatedAt` (`isPinned` comes back as 0/1).

## The rule

**Documents (guides, how-tos, procedures, notes, explanations):**
- `language` = `doc`
- Markdown goes in `docs` (Snippet documentation). Put commands inside fenced code blocks in the Markdown.
- `code` = `""`. Never put document Markdown in the Code area.

**Real code (scripts, one-liners, config files meant to be copied/run):**
- `language` = the actual language
- The code goes in `code` (Code area)
- `docs` is optional: a short Markdown explanation of usage.

Mixed request (a guide that also has a reusable script): make a `doc` snippet for the guide and a
separate code snippet for the script; mention the script's title in the doc.

## Workflow

1. **Search first** to avoid duplicates: `search_snippets` with `query` (substring of title/description) and/or `tags`/`languages`. All three empty returns an empty list, so always pass something. Try 2 keywords.
2. **Existing match** -> `update_snippet` (partial: only passed fields change). Do not create a near-duplicate.
   - Passing `tags` REPLACES the whole list; the `language` tag is re-added automatically, so do not list it.
   - To clear a field pass `""`, not null (null = leave unchanged).
   - Changing document-style content that was wrongly placed in `code`: set `language: "doc"`, `docs: "<markdown>"`, `code: ""`, and re-send `tags` without the stale old-language tag.
3. **No match** -> `create_snippet` with `title`, `language`, `code` (required, `""` for docs), plus `description`, `docs`, `tags`.
4. **Verify** with `get_snippet` (id from the response): confirm `language`, that `docs` has the Markdown, `code` is empty for documents, and the tags are right. Report the id.

## Content rules

- Write the document in the language the user is using; keep it simple and scannable (headings, numbered steps, a Notes section).
- Keep snippets generic and reusable: no secrets, API keys, passwords, tokens, personal names, emails, or private hostnames/IPs. Use placeholders like `<owner>/<repo>`.
- Mask or omit anything you would not paste into a public repo.
- Suggested tags: topic + platform (e.g. `ios`, `macos`, `sideload`), lowercase, 3-6 tags.
- Do not delete snippets without explicit user confirmation.
