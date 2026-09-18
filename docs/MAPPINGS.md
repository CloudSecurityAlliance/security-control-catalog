# Creating Mappings in the SCC

A **mapping** describes the relationship between controls in one framework (the *source*) and controls in another framework (the *target*). Mappings live inside a catalog's `mappings:` section and are validated automatically by `tools/catalog-validator.rb` on every pull request.

## File layout

Mappings are included into a `catalog.yaml` via the `$include` mechanism described in `STRUCTURE.md`. The conventional layout is one subdirectory per target framework:

```
catalog/<org>/<name>/<version>/       ← for the SCC itself
frameworks/<org>/<name>/<version>/    ← for external frameworks
  catalog.yaml              ← includes the mapping via $include
  mappings/
    <target-framework>/
      mappings.yaml         ← the mapping file
      acknowledgments.yaml  ← optional, contributors for this mapping
```

The `catalog.yaml` entry looks like:

```yaml
mappings:
  - $include: mappings/eu-ai-act/mappings.yaml
  - $include: mappings/iso-iec-42001-2023/mappings.yaml
```

## Mapping set header

Each included file defines one **mapping set** — all entries sharing the same target framework. The header declares the target and optional metadata:

```yaml
target_resource: "/frameworks/europa.eu/ai-act/2024/catalog.yaml"
name: EU AI Act
note: Covers high-risk AI systems only.   # optional
entries:
  - ...
```

Fields:

- `target_resource` (required in single-target mode): absolute path to the target catalog within the repository.
- `name` (optional): human-readable name for the target framework.
- `note` (optional): free-text context for the mapping set (e.g. scope limitations).
- `entries` (required): the list of individual mapping entries (see below).

The target catalog must already exist in the repository. The validator will reject any `target_resource` path that does not resolve to a known catalog.

## Mapping entries

Each entry links one or more source controls to zero or more target controls, and records the gap assessment:

```yaml
entries:
  - sources:
      - A&A-01
    targets:
      - Article 17 (1) (a)
      - Article 43 (2)
    gap_level: No Gap
    analysis: Full Alignment
    addendum: N/A

  - sources:
      - A&A-02
    targets:
      - Article 21 (1)
      - Article 43 (2)
    gap_level: Partial Gap
    analysis: |-
      The EU AI Act partially covers this requirement through Articles 21 and 43,
      but does not mandate an annual cadence for independent audits.
    addendum: Require annual audits and reference to recognized assurance standards.

  - sources:
      - A&A-05
    targets: []
    gap_level: Full Gap
    analysis: No equivalent provision found in the target framework.
    addendum: Consider adding an explicit control for this area.
```

Fields:

- `sources` (required, at least one): component IDs from the source catalog.
- `targets` (required): component IDs from the target catalog. Use `[]` when there is no mapping (which should correspond to a `Full Gap`).
- `gap_level` (required): one of the three CSA gap values — see [Gap levels](#gap-levels) below.
- `analysis` (optional): narrative rationale, ranging from a short label (`Full Alignment`) to several paragraphs.
- `addendum` (optional): a short, actionable recommendation to close or clarify the gap, or `N/A`.

### Component references

A component reference is simply the `id` of the component as declared in the catalog. Because IDs are required to be unique within a catalog, there is no ambiguity.

```yaml
sources:
  - A&A-01          # single control as source
targets:
  - Article 17 (1)  # component id in the target catalog
```

The validator checks that every referenced ID exists in the corresponding catalog and will report an error with the file name and line number if it does not.

## Multi-target mappings

When a single mapping naturally spans more than one target catalog (for example, ISO 42001 together with ISO 27001 and ISO 27002), use `target_resources` instead of `target_resource`. This defines a map of short *aliases* to catalog paths:

```yaml
target_resources:
  iso42001: "/frameworks/iso.org/iec-42001/2023/catalog.yaml"
  iso27001: "/frameworks/iso.org/iec-27001/2022/catalog.yaml"
  iso27002: "/frameworks/iso.org/iec-27002/2022/catalog.yaml"
name: ISO/IEC 42001, 27001 & 27002
entries:
  - ...
```

In multi-target mode every target reference must be prefixed with `alias:` to identify which catalog it belongs to:

```yaml
entries:
  - sources:
      - AIS-01
    targets:
      - iso42001:A.6.2.1
      - iso27001:A.8.25
      - iso27002:8.25
    gap_level: No Gap
    analysis: Full Alignment
    addendum: N/A
```

Rules:

- `target_resource` and `target_resources` are mutually exclusive.
- Alias names must be lowercase alphanumeric with hyphens (`^[a-z][a-z0-9-]*$`).
- Every target in the `entries` list must start with a declared alias followed by `:`.
- The validator checks that the component ID after the `:` exists in the catalog mapped to that alias.

## Gap levels

| Value | Meaning |
|---|---|
| `No Gap` | The source requirement is fully covered by the target framework. |
| `Partial Gap` | The source requirement is partially covered — some aspects are addressed, others are not. |
| `Full Gap` | The source requirement has no coverage in the target framework. |

## Validation

If you have ruby installed on your system, you can run the validator locally before submitting a pull request:

```
bundle exec ruby tools/catalog-validator.rb
```

The validator checks:

- All `target_resource` / `target_resources` paths resolve to a known catalog in the repository.
- Every component ID in `sources` exists in the source catalog.
- Every component ID in `targets` (or `alias:id` in multi-target mode) exists in the corresponding target catalog.
- The format of alias-prefixed references is correct in multi-target mode.

Errors are reported with the exact file and line number of the offending reference. In a pull request, GitHub Actions runs the same check automatically and surfaces errors as inline annotations on the diff.

## Reverse mappings

A *reverse mapping* has the external framework as the source and a CSA catalog (e.g. AICM) as the target. Rather than placing it in the AICM's mapping directory, it lives in the external framework's catalog directory:

```
frameworks/nist.gov/sp800-53/rev5/
  catalog.yaml
  mappings/
    aicm-1.1/
      mappings.yaml    ← source is SP800-53, target is AICM
```

The `source_resource` field can be left implicit (defaults to the enclosing catalog) or stated explicitly if needed:

```yaml
target_resource: "/frameworks/cloudsecurityalliance.org/aicm/1.1/catalog.yaml"
source_resource: "/frameworks/nist.gov/sp800-53/rev5/catalog.yaml"  # explicit, optional
entries:
  - ...
```
