# Catalog Validation Reference

This document describes all the checks performed by `tools/catalog-validator.rb`
when it validates the catalog files in this repository. Checks are listed in the
order they run, grouped by what they are looking for.

Each catalog file is validated on its own first (sections 1–7), and then all
catalogs are validated together as a group to check cross-catalog relationships
(sections 8–9).

---

## 1. File loading

Before any content checks can happen, the tool must be able to read the file.

**YAML syntax** — The file must be valid YAML. A misplaced colon, wrong
indentation, or an unclosed quote will cause this check to fail with the exact
line number of the problem.

**`$include` directives** — Catalog files can be split across multiple files
using the special `$include` key. A relative path (e.g. `components/controls.yaml`)
is resolved from the directory of the file containing the `$include`. A path
starting with `/` (e.g. `/frameworks/shared/intro.md`) is resolved from the
repository root (the directory the validator is run from), not from the
filesystem root. The tool resolves every include and reports an error if:

- An included file does not exist.
- An included file has an unsupported extension (only `.yaml`, `.yml`, `.txt`,
  and `.md` are allowed).
- Two files include each other in a loop (circular include).
- A mapping contains `$include` alongside other keys — `$include` must be the
  only key in its mapping.

> **Example error:** `Included file not found: components/controls.yaml`
> (with the file name and line number of the `$include` directive that failed)

---

## 2. Schema validation

Once the file is loaded, its overall structure is checked against the catalog
schema (`schema/catalog.schema.json`).

**Required top-level fields** — Every catalog must have all five of these:

| Field | Meaning |
|-------|---------|
| `name` | Full name of the framework, e.g. `"ISO/IEC 42001:2023"` |
| `acronym` | Short name, e.g. `"iso42001"` |
| `version` | Version string, e.g. `"2023"` |
| `url` | A URL pointing to the framework's home page |
| `components` | The list of domains, controls, articles, etc. |

**Component fields** — Every component (control, domain, article, etc.) must
have an `id` and a `class`. Extra fields that are not part of the schema are
rejected.

**Documentation entries** — Each entry in `documentation` must have a `label`.
Its `content` may be a Markdown string, any other string (such as a file path
to an image), or arbitrary structured YAML.

**Mapping structure** — A mapping set must specify either a single target
catalog (`target_resource`) or multiple target catalogs (`target_resources`),
never both at the same time and never neither.

In multi-target mode, every entry's target references must follow the format
`alias:id` where `alias` is a short identifier declared in `target_resources`.

> **Example error:** `value at '/components/0' is not valid: required property
> 'class' is missing`

---

## 3. Version consistency

The version declared inside the catalog file must be consistent with the folder
path where the file lives.

The folder path where the file lives — either `catalog/<organization>/<name>/<version>/catalog.yaml`
(for the SCC) or `frameworks/<organization>/<name>/<version>/catalog.yaml` (for external
frameworks) — determines the expected version. The `version:` field inside the file must
either exactly match that folder version, or start with it (to allow a full
version string like `"1.1.0"` in a `1.1` folder).

> **Example error:** `version in file path (1.0) does not match version in
> catalog (2.0)` — pointing at the `version:` line in the file.

---

## 4. Unique IDs

Every component anywhere in the catalog — including those nested inside domains
or sub-domains — must have an ID that is unique within the catalog. The same ID
cannot appear twice, even if the duplicates are in different parts of the file.

> **Example error:** `Duplicate component id 'A001'` — reported at both
> occurrences, so the problem is easy to locate.

---

## 5. Internal references

Several sections of a catalog can reference control IDs from the same catalog.
The tool checks that every such reference points to an ID that actually exists.

**Assessment questionnaire** — If the catalog has an `assessment_questionnaire`
section, each question's `control_id` must match an ID declared in `components`.

**Auditing guidelines** — If the catalog has an `auditing_guidelines` section,
each guideline's `control_id` must match an ID in `components`.

**Implementation guidelines** — Same check for the `implementation_guidelines`
section.

**Mapping sources** — If the catalog has a `mappings` section, each entry lists
one or more `sources` (the controls in this catalog being mapped). Every source
must be a valid component ID.

> **Example error:** `Unknown control reference 'A099'` — pointing at the line
> where the bad reference appears, with an include chain if the reference is in
> a separate file.

---

## 6. Allowed values

When a catalog declares `prop_definitions` (a vocabulary of allowed control
properties), the tool checks that every component's `props` section stays within
that vocabulary.

**Unknown prop keys** — A component cannot use a prop key that is not declared
in `prop_definitions`.

> **Example:** If `prop_definitions` lists `application`, `frequency`, and
> `type`, then a control with `props: { severity: high }` would fail because
> `severity` was never declared.

**Boolean props** — If a prop is declared as `boolean`, its value must be
exactly `true` or `false`. A string like `"yes"` or `"true"` is not accepted.

**String props with a fixed vocabulary** — If a prop is declared with
`allowed_values`, every value used on a component must appear in that list.

> **Example:** If `frequency` allows `["Every 3 months", "Every 6 months",
> "Every 12 months"]`, then `frequency: Every year` would fail.

**Applicability values** — The same type and allowed-value rules apply to the
`applicability` section (which maps controls to dimensions such as threat
categories or deployment models). Boolean dimensions must get `true`/`false`,
and string dimensions with a fixed vocabulary must use one of their declared
values. In addition, every `control_id` listed in an applicability dimension
must be an ID declared in `components`.

> **Example error:** `Unknown control reference 'GHOST' in applicability
> dimension 'ownership'`

---

## 7. CSA catalog structure

Catalogs published by the Cloud Security Alliance (those under a
`cloudsecurityalliance.org` folder, such as the SCC and AICM) must also follow
the CSA control-matrix layout. These checks are skipped for all other
organizations.

**Domains** — Every top-level component must have `class: domain`, an ID of
one to four capital letters optionally joined by `&` (e.g. `AIS`, `A&A`), a
non-blank `title`, and at least one control.

**Controls** — Every component directly inside a domain must:

- have `class: control`;
- have an ID of the form `<DOMAIN>-<NN>` (e.g. `AIS-01`), where the prefix
  matches the parent domain's ID;
- be a leaf (no nested `components`);
- have a non-blank `title` and a non-blank `content` (the control
  specification).

> **Example error:** `Control id 'DSP-03' prefix 'DSP' does not match parent
> domain 'AIS'`

**Assessment questionnaire** — If the catalog has an `assessment_questionnaire`:

- each question ID must have the form `<CONTROL-ID>.<n>` (e.g. `AIS-01.1`);
- the question's `control_id`, when given, must match the ID prefix;
- the questions of each control must be numbered 1, 2, 3, … with no gaps or
  duplicates.

A control that has no questions produces a warning, not an error.

> **Example error:** `Question 'AIS-01.3': expected number 2 for control
> 'AIS-01', got 3 (gap or duplicate in question sequence)`

**Documentation files** — When a `documentation` entry's `content` is a path
to an image or PDF (`.png`, `.jpg`, `.jpeg`, `.gif`, `.svg`, `.pdf`), that
file must exist, relative to the catalog's directory.

> **Example error:** `Documentation 'diagram': file not found at
> catalog/cloudsecurityalliance.org/scc/1.0/images/diagram.png`

---

## 8. Cross-catalog mappings

After all catalogs are loaded, the tool checks every mapping that points to
another catalog. This catches broken links between frameworks.

### Target catalog must exist

Each mapping set names one or more target catalogs by their repository path
(e.g. `/frameworks/iso.org/iec-42001/2023`). That path must correspond to a
catalog that was actually found and loaded. If the target catalog is missing or
the path is wrong, every entry in that mapping set cannot be verified.

> **Example error:** `Mapping target catalog not found:
> /frameworks/iso.org/iec-42001/2023`

### Target IDs must exist

Each mapping entry lists `targets` — the specific controls or clauses in the
target catalog that the source control maps to. Every target must be a component
ID that actually exists in the target catalog.

> **Example (single-target mapping):** A mapping from AICM to ISO 27001 has
> target `A.5.99`. If ISO 27001 has no control with that ID, the tool reports
> `Unknown target reference 'A.5.99' in frameworks/iso.org/iec-27001/2022/catalog.yaml`.

> **Example (multi-target mapping):** A mapping from AICM to both ISO 42001
> and ISO 27001 uses alias-prefixed targets like `iso42001:A.6.2.1`. The tool
> checks that `iso42001` is a declared alias, and that `A.6.2.1` is a real ID
> in the ISO 42001 catalog.

In multi-target mode, the tool also checks that every target uses the
`alias:id` format (a target written without a colon is an error), and that the
alias used is one that was declared in `target_resources`.

### Gap level consistency

Mapping entries can carry an optional `gap_level` that describes how well the
source control is covered by its targets:

| `gap_level` | Meaning | Required targets |
|-------------|---------|-----------------|
| `Full Gap` | The target framework has no coverage at all | `targets` must be **empty** |
| `Partial Gap` | Some coverage exists but it is incomplete | `targets` must be **non-empty** |
| `No Gap` | Full coverage | `targets` must be **non-empty** |

Saying `Full Gap` but listing targets would be contradictory, as would saying
`Partial Gap` or `No Gap` while providing no targets. Both cases are reported as
errors.

> **Example error:** `'Full Gap' entry must have empty targets (3 found)` —
> pointing at the `targets:` line in the mapping file.

---

## 9. Cross-catalog origins

Controls may carry an optional `origin` field — a list of path strings that
record which controls in other frameworks a given control was derived from or
inspired by. Each origin is written as:

```
/<namespace>/<org>/<name>/<version>#<control-id>
```

where `<namespace>` is the top-level directory of the referenced catalog (`catalog` or `frameworks`).

For example, a control in the SCC that was based on AICM AI-01 would carry:

```yaml
origin:
  - /frameworks/cloudsecurityalliance.org/aicm/1.1#AI-01
```

The field is optional and may list multiple sources when a control draws from
several frameworks.

### Origin catalog must be loaded

The catalog referenced by the path before `#` must correspond to a catalog that
was found and loaded in the same run. If the namespace, org, name, or version does not
match any known catalog, the tool reports an error.

> **Example error:** `Origin catalog not found: /frameworks/cloudsecurityalliance.org/aicm/1.1
> (referenced from 'MY-01')`

### Origin control must exist

The control ID after `#` must be a component that actually exists in the
referenced catalog.

> **Example error:** `Unknown origin control 'AI-99' in /frameworks/cloudsecurityalliance.org/aicm/1.1
> (referenced from 'MY-01')`

---

## Error location reporting

All errors include a precise file name and line number. When the catalog is
split across multiple files using `$include`, the error also shows the chain of
include directives that led to the problem, so it is always clear which file to
open and which line to fix.
