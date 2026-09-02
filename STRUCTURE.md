# Security Control Catalog (SCC) -- High level specification

This document proposes a high-level specification for the content of the Security Control Catalog (SCC) repository.

The SCC's description is as follows :

> The CSA Control Catalog is a comprehensive machine-readable cybersecurity control framework and toolset designed 
  to unify and streamline the management of security controls across varying technology implementations and 
  environments, from cloud to GenAI solutions. It serves as a single source of truth for security requirements, 
  integrating all the relevant standards, best practices, laws and regulations into one coherent control framework. 

We will use the current [AICM/CCM github repository](https://github.com/CloudSecurityAllianceCI/cloud-controls-matrix) 
as an inspiration where appropriate, referencing it as the _CCM legacy repository_.

This specification is considered as "high-level" since it omits some details or defers to the current CCM legacy 
repository where relevant. 

## File naming

Each control catalog, standard, regulation or requirement set is listed in a `catalog.yaml` file in the SCC repository 
with a path structured as follows:

```
catalogs/<organization>/<acronym>/<significant_version>/catalog.yaml
```

Where:

* `organization` is a unique organization identifier, typically the organisation's main domain name (e.g. 'cloudsecurityalliance.org' or 'nist.gov')
* `acronym` is a short name that identifies the catalog in the context of the organization (e.g. 'ccm' or 'sp800-53')
* `significant_version` describes the minimum necessary version information necessary to distinguish variations of the catalog for the purpose of mappings (e.g. '4.1' or 'rev5'). In the absence of a version, the year of creation of the catalog may be used.

All elements are lower case.

Examples:

- catalogs/cloudsecurityalliance.org/aicm/1.1/catalog.yaml
- catalogs/nist.gov/sp800-53/rev5/catalog.yaml
- catalogs/europa.eu/gdpr/2016.669/catalog.yaml

Note that for the CCM or AICM, we would not distinguish the revision number in the version:

- Correct: `catalogs/cloudsecurityalliance.org/aicm/1.1/catalog.yaml` 
- Incorrect: `catalogs/cloudsecurityalliance.org/aicm/1.1.0/catalog.yaml`

CSA uses a 3 part version number for the CCM and AICM: major, minor, and revision. The proposed organization means 
that a new 'tree' will be created in the repository each time we change major or minor version, but not when there's
a change in the revision number. 

## File splitting

The `catalog.yaml` contains several sections such as `components`, `auditing_guidelines`, `acknowledgments`, etc.

Each section can be extracted into an external file by using the YAML key `$include` with a file name value 
representing either: 

- a relative path from the enclosing file (here `catalog.yaml`) if the value does not start with '/'
- an absolute path from the root of the repository if the value starts with '/'

Using the `$include` key with a file name results in the replacement of the `$include` key by the content of the file.
If the file is YAML, the content is added to the current YAML structure. If the file is not a YAML file, the content is
added as a string scalar.

The `catalog.yaml` may therefore look like this:

```yaml
name: Cloud Controls Matrix
acronym: CCM
version: 4.1.0
url: https://cloudsecurityalliance.org/artifacts/cloud-controls-matrix-v4/
description:
  $include: introduction.md
auditing_guidelines:
  $include: auditing_guidelines/auditing_guidelines.yaml
acknowledgments:
  - $include: auditing_guidelines/acknowledgments.yaml
  - $include: implementation_guidelines/acknowledgments.yaml
  - $include: mappings/nist-sp800-53/acknowledgments.yaml
  ...
```

This mechanism allows the content of the catalog to be split into smaller, more manageable parts, that correspond to
the interests of potentially different groups of contributors. 

In the legacy CCM repository, automated tools relied on conventions to find information: for example, the auditing
guidelines were expected to be in a subdirectory called 'auditing-guidelines', in a file called 'dataset.yaml' within
that directory. With this include mechanism, no such convention is needed and this should facilitate the work of 
automated tools that process the catalog.

## Core catalog structure

The SCC should represent security catalogs like the Cloud Security Alliance CCM where controls are grouped into 
domains, but also other types of requirements that have different structures such as "chapters", "articles", 
"requirements", etc.

To provide this flexibility, we will represent control catalogs and other frameworks, including legal requirements with
the YAML structure called `components`. `components` is an array of objects, each representing a component with the 
following fields:

- `id`: required, a part identifier (e.g. a control id), which is unique within the whole catalog
- `class`: required, specifies the part type (e.g. "domain", "control", "article", etc.).
- `title`: optional, the title of the part.
- `content`: optional, the content of the part (e.g. control description)
- `label`: optional, a human-readable identifier of the part used as an alternative to `id`, if present, in generated documentation.
- `props`: optional, key-value pairs that represent context-specific attributes of the part (e.g. "lite: true"). The allowed keys and their value types are declared in `prop_definitions` (see below); if `prop_definitions` is present in the catalog, only listed keys are valid.
- `components`: optional, an array of components (nested).

For example, the following YAML describes the 3 first controls of the CCM 4.1, in the A&A domain. 

```yaml
name: Cloud Controls Matrix
acronym: CCM
version: 4.1.0
url: https://cloudsecurityalliance.org/artifacts/cloud-controls-matrix-v4/
components:
  - id: A&A
    class: domain
    title: Audit & Assurance
    components:
      - id: A&A-01
        class: control
        title: Audit and Assurance Policy and Procedures
        content: |
          Establish, document, approve, communicate, apply, evaluate, and maintain audit and assurance policies 
          and procedures and standards. Review and update the policies and procedures at least annually, or upon 
          significant changes.
      - id: A&A-02
        class: control
        title: Independent Assessments
        content: |
          Conduct independent audit and assurance assessments according to relevant standards at least annually.
        props: 
          lite: true
      - id: A&A-03
        class: control
        title: Risk Based Planning Assessment
        content: |
          Perform independent audit and assurance assessments according to risk-based plans and policies, and in 
          response to significant changes or emerging risks.
        props:
          lite: true
```

The validation criteria for the `class` attribute will be refined later. There will likely be restrictions on the 
allowed values. For CSA-specific content, additional constraints might be necessary, such as allowing the 'control' 
class only if nested within a 'domain' class for example.

Beyond `domain` and `control`, analysis of the AICM legacy dataset shows that a `control` also carries a small, 
framework-controlled attribute in `props` that is required for every AICM/CCM control:

- `control_type`: one of `Cloud-Specific`, `Cloud & AI Related`, `AI-Specific` for AICM (CCM only ever uses 
  `Cloud-Specific`, i.e. the property is effectively always the same value and could be omitted for CCM). This 
  vocabulary is declared in `prop_definitions` for the catalog (see [prop_definitions](#prop_definitions) below).

## Component references

There are many places where references to component are needed, for example each implementation guideline will 
reference a component that corresponds to a control. Mappings will reference both components in a source framework 
and in a destination framework. 

A component reference can have two forms: a **short reference** and a **fully qualified reference**.

The **short reference** simply corresponds to the `id` of the component within the current control framework/version, 
defined by the current framework/version repository tree. Because component identifiers are required to be unique 
within a framework, there is no ambiguity about which component is referenced, as long as the context is clear in 
terms of framework/version. 

The **fully qualified reference** is constructed by concatenating:

1. The path to the `catalog.yaml` file in the repository, prefixed with `/`.
2. The identifiers (`id` values) of all the components needed to reach the referenced component, each separated with a '/', starting from the most high-level component down to the referenced component itself.

When no identifier is present for part 2, the component reference is considered as a reference to the catalog as a 
whole.

For example, given the CCM catalog in the example above, the following two component references correspond to the same
component, namely control 'A&A-03', in the context of the CCM 4.1:

- A&A-03
- /catalogs/cloudsecurityalliance.org/ccm/4.1/A&A/A&A-03

Additionally:

- The 'A&A' domain has the following fully qualified reference: `/catalogs/cloudsecurityalliance.org/ccm/4.1/A&A`
- The CCM 4.1 catalog has the following fully qualified reference: `/catalogs/cloudsecurityalliance.org/ccm/4.1`

In almost all cases, using a short reference is the right choice. Fully qualified references are only needed in
cases where context is required, such as in the description of sources and destination control frameworks in 
mappings.

> Note: Fully qualified references were inspired by the SecID construction proposed in the CSA STIX extension discussion. 

## Catalog content

The `catalog.yaml` file must have the following attributes:

- `name`: The full name of the framework
- `acronym`: The acronym or short name of the framework.
- `version`: The full version of the framework, including revision number when neccessary.
- `url`: A URL that references the framework.
- `components`: as described previously.

These are the only elements required for all frameworks stored in the SCC. We might want to add fields such as
authors or copyright information in the near future.

The following paragraphs describe additional sections that are used only for frameworks, expanded with field-level
detail derived from the actual CCM/AICM legacy datasets (`data/ccm` and `data/aicm` in the CCM legacy repository).

A recurring pattern is worth calling out up front, because it appears independently in at least three sections below
(`applicability`, `auditing_guidelines`, and `output`): whenever a field's value is meant to come from a closed,
framework-specific list (an actor, an ownership category, a lifecycle stage, a spreadsheet dropdown), the legacy data
either leaves it as unvalidated free text or documents the list only in prose (`taxonomy.yaml`). Each subsection below
proposes declaring that vocabulary explicitly, next to where it is used, following the same `actors` pattern already
adopted for `auditing_guidelines`. This is called out per-section rather than unified into one generic construct, so
that each section's schema stays self-contained and easy to validate independently; a shared `vocabulary` primitive
could be considered later if the repetition becomes a maintenance burden.

### prop_definitions

The `prop_definitions` section declares the closed vocabulary of keys that may appear in any component's `props` map within this catalog. Each entry names a key and constrains its allowed values:

```yaml
prop_definitions:
  - key: control_type
    value_type: string
    allowed_values: [Cloud-Specific, Cloud & AI Related, AI-Specific]
  - key: lite
    value_type: boolean
```

Fields:

- `key` (required): the prop key name, used as-is in each component's `props` map.
- `value_type` (required): the shape of the value — `boolean`, `string`, or `string[]`, using the same vocabulary as `applicability` dimensions.
- `allowed_values` (optional, recommended for `string`/`string[]` keys): the closed set of valid values. If omitted, any value of the declared type is accepted.

`prop_definitions` is optional for a catalog, but if present it acts as a closed schema: a component's `props` map may only use keys listed here. This constraint cannot be enforced by JSON Schema alone (cross-field validation), but a secondary validation pass should check it.

### acknowledgments

The `acknowledgments` section lists one or more named groups of contributors. Based on `data/aicm/acknowledgments.yaml`:

```yaml
acknowledgments:
  - name: AICM 1.1
    content:
      - title: Authors
        names:
          - Marina Bregkou
          - Sanitra Angram
          - Kurt Seifried
          # ...
      - title: Contributors
        names:
          - T. Devon Artis
          # ...
      - title: Reviewers
        names:
          - Faizan Ali
          # ...
  - name: AI-CAIQ 1.1.2
    content:
      - title: Authors
        names:
          - Sophie Ann
          # ...
      - title: Reviewers
        names:
          - John Smith
          # ...
```

Fields:

- `title` (required): the name of the acknowledgment group (e.g. "Authors", "Contributors", "Reviewers", "Editorial
  Team"). This is framework-specific and not a fixed enum — AICM currently uses five groups, CCM may use a different
  set.
- `names` (required): an ordered list of strings, each naming an individual. Names may carry a free-text
  parenthetical annotation (e.g. `"Marina Bregkou (CSA)"` to denote affiliation); this is not currently a separate
  structured field.

Per the file-splitting mechanism, individual mapping subtrees can contribute their own acknowledgments file (e.g.
`data/aicm/mappings/EU_AI_ACT/acknowledgments.yaml`) that gets folded in via `$include`, so a mapping's contributors
can be acknowledged separately from the core catalog's contributors.

### applicability

The `applicability` section captures one or more **classification dimensions** that apply to controls — for example,
which layer of the AI/cloud stack a control is architecturally relevant to, which lifecycle phase it applies to, who
owns it under the SSRM, or which threat category it addresses. In the legacy repository each dimension is a separate
file (`data/aicm/applicability/{ownership,architectural-relevance,lifecycle-relevance,threat-category}.yaml`;
`data/ccm/applicability/{architectural-relevance,organizational-relevance,ownership}.yaml`) but all follow the same
underlying shape, which we propose to keep and make explicit:

```yaml
applicability:
  - dimension: ownership
    name: |-
      Typical Control Applicability and Ownership
      (GenAI Service Delivery Layers)
    value_type: string
    categories:
      - title: Cloud/AI Processing Infrastructure (PI)
        values:
          - control: A&A-01
            value: Shared across the supply chain
          - control: A&A-03
            value: Shared Cloud Service Provider-Model Provider (Shared CSP-MP)
          # ... one entry per control
  - dimension: architectural-relevance
    name: Architectural Relevance - AI Stack Components
    value_type: boolean
    categories:
      - title: Physical
        values:
          - control: A&A-01
            value: true
          - control: AIS-01
            value: false
          # ...
  - dimension: lifecycle-relevance
    name: Lifecycle Relevance
    value_type: string[]
    categories:
      - title: Preparation
        values:
          - control: A&A-01
            value: [Data collection, Data curation, Data storage]
          - control: A&A-05
            value: [N/A]
          # ...
      - title: Development
        values:
          # ...
  - dimension: threat-category
    name: Threat Category
    value_type: boolean
    categories:
      - title: Model manipulation
        values:
          - control: A&A-01
            value: true
          # ...
```

Fields:

- `dimension` (required): a short, machine-friendly identifier for the classification axis (e.g. `ownership`,
  `architectural-relevance`, `lifecycle-relevance`, `threat-category`, `organizational-relevance`). The set of
  dimensions is framework-defined — CCM uses three, AICM uses four, and the specific dimension names differ between
  them (CCM's `organizational-relevance` has no AICM equivalent; AICM's `lifecycle-relevance` and `threat-category`
  have no CCM equivalent).
- `name` (required): the human-readable title of the dimension, as currently stored in each file's top-level `name`.
- `description` (optional): free-text description of the dimension (present in the legacy files but often empty).
- `value_type` (new, recommended): declares the shape of `value` used throughout this dimension, since the legacy
  data mixes three different shapes without stating so explicitly — `boolean` (`architectural-relevance`,
  `threat-category`, CCM's `organizational-relevance`), a single enumerated `string` (`ownership`), or a list of
  strings, `string[]` (`lifecycle-relevance`, where a control can apply to several sub-stages of a phase at once).
  Declaring this makes the data self-describing and lets a schema validator pick the right check per dimension.
- `allowed_values` (new, recommended for `string`/`string[]` dimensions): the closed vocabulary `value` must be
  drawn from — for `ownership` this is the set of SSRM roles (`Owned by the Cloud Service Provider (CSP)`, `Shared
  across the supply chain`, etc.); for `lifecycle-relevance` it is the set of lifecycle (sub-)stage names. Both are
  currently documented only as prose in `taxonomy.yaml`, so a typo in a control's ownership value is not caught by
  anything today. This mirrors the `actors` vocabulary already proposed for `auditing_guidelines` below.
- `categories` (required): a list of `{title, values}`. `title` is the row grouping within the dimension — a stack
  layer for `ownership`/`architectural-relevance`, a threat name for `threat-category`, a lifecycle phase for
  `lifecycle-relevance`. `values` is a list of `{control, value}` pairs, one per control the dimension covers, where
  `control` is a short component reference and `value`'s shape matches the dimension's `value_type`.

Note that `lifecycle-relevance` is structurally two levels deep: the outer `title` (e.g. "Preparation") is a lifecycle
phase from `taxonomy.yaml`'s `Lifecycle` category, and each control's `value` is itself a list of the specific
sub-stages of that phase (e.g. "Data collection", "Data curation") the control applies to, or `[N/A]` if none apply.

CCM's service delivery ownership data follows this exact same shape, with deployment models (`IaaS`/`PaaS`/`SaaS`)
as categories and a 3-value vocabulary (`CSP-Owned`, `CSC-Owned`, `Shared`). It is modeled as an `applicability`
dimension with `dimension: service-delivery-ownership` rather than as a separate top-level section.

### assessment_questionnaire

The `assessment_questionnaire` section contains the CAIQ (Consensus Assessments Initiative Questionnaire) or, for
AICM, the AI-CAIQ. Based on `data/aicm/caiq/primary-dataset.yaml`:

```yaml
assessment_questionnaire:
  name: AI Consensus Assessments Initiative Questionnaire
  acronym: AI-CAIQ
  version: 1.1.0
  questions:
    - id: A&A-01.1
      control_id: A&A-01
      body: |-
        Are audit and assurance policies, procedures, and standards
        established, documented, approved, communicated, applied,
        evaluated, and maintained?
    - id: A&A-01.2
      control_id: A&A-01
      body: Are audit and assurance policies, procedures, and standards reviewed and updated at least annually or upon significant changes?
```

Fields:

- `name`, `acronym`, `version` (required): metadata for the questionnaire itself. Note that in the legacy data these
  can drift from the parent catalog's own `name`/`acronym`/`version` — the AICM 1.1.1 catalog ships an AI-CAIQ still
  versioned `1.1.0`. Worth deciding explicitly whether the questionnaire is allowed its own independent version, or
  whether it should always inherit the parent catalog's `version` (in which case the field would be redundant and
  could be dropped).
- `questions` (required): a list of `{id, control_id, body}`.
  - `id`: currently a dotted short reference, `<control-id>.<n>` (e.g. `A&A-01.1`), unique within the questionnaire.
  - `control_id`: a short reference to the control this question assesses.
  - `body`: the question text, sometimes containing lettered sub-parts (e.g. IPY-01.1's "a./b./c./d." list) as plain
    multi-line text.

Given that `components` is meant to be a general-purpose way to represent any typed, nested, referenceable part of a
framework (per "Core catalog structure" above), it's worth noting that a CAIQ question could instead be
modeled as a `component` with `class: question`, nested directly under its parent control component, using the same
`id` (`A&A-01.1`) and `content` (the question body) fields already defined for controls, rather than as a separate
flat list cross-referencing `control_id`. 

We propose to let the questionnaire remain seperate, as we did in the legacy CCM repo.

### auditing_guidelines

The `auditing_guidelines` section provides, per control, guidance for auditors organized by actor/role. The legacy
CCM format uses one row per control with an optional YAML key per actor:

```yaml
guidelines:
  - control_id: A&A-01
    csp: |
      Control Ownership Rationale.
      The Cloud Service Provider (CSP) and Cloud Service Customer (CSC) ...
```

We propose declaring the actor vocabulary explicitly and grouping guidance entries by control, with a nested list
of per-actor content blocks under each control:

```yaml
auditing_guidelines:
  actors:
    - label: csp
      name: Cloud Service Provider
    - label: csc
      name: Cloud Service Consumer
  guidelines:
    - control_id: A&A-01
      entries:
        - actor: csp
          content: |
            Control Ownership Rationale.
            The Cloud Service Provider (CSP) and Cloud Service Customer (CSC) ...
        - actor: csc
          content: |
            ...
    - control_id: A&A-02
      entries:
        - actor: csp
          content: |
            ...
```

Fields:

- `name` (optional): a human-readable name for the guidelines section (e.g. "CCM 4.1 Auditing Guidelines").
- `actors` (required): a list of `{label, name}` declared once per catalog. This vocabulary is framework-specific —
  CCM uses two actors (`csp`, `csc`); AICM uses five (`AP`, `OSP`, `MP`, `AIC`, `CSP`, per
  `data/aicm/spreadsheet-schema.yaml`'s `auditing` sheet columns).
- `guidelines` (required): a list of `{control_id, entries}`, one entry per control that has guidance.
  - `control_id`: a short reference to the control.
  - `entries` (required, at least one): a list of `{actor, content}` blocks for that control.
    - `actor`: one of the `label` values declared in `actors`.
    - `content`: the guidance text for that actor and control, in Markdown.

A control with no guidance for any actor simply has no entry in `guidelines`, rather than an empty `entries` list.

### change_log

The `change_log` section records the release history of the framework. Based on `data/aicm/change-log.yaml`:

```yaml
change_log:
  name: AICM v1.1 Change Log
  releases:
    - version: AICM v1.1.1
      date: 2026-07-13
      changes:
        - description: >-
            Added the AIUC-1 Mapping and the NIST AI RMF & AI 600-1.
          component: mappings
        - description: >-
            Updated the SEF-06 control's question which contained two versions
            of the control's self-assessment question. The alternative version
            is kept as more correct.
          component: assessment_questionnaire
    - version: AICM v1.0.0
      date: 2025-06-25
      changes:
        - description: Initial release of the AICM v1.
          component: components
```

Fields:

- `name` (required): title of the change log.
- `releases` (required): a list of `{version, date, changes}`, most recent first in the legacy data.
  - `version`: the full release string, which may include the revision (e.g. `AICM v1.1.1`) — note this can differ
    from the enclosing `catalog.yaml`'s own `version`, since a single `significant_version` tree (e.g. `1.1`) covers
    multiple revisions (`1.1.0`, `1.1.1`).
  - `date`: recommend normalizing to ISO 8601 (`YYYY-MM-DD`); the legacy data uses `YYYY/MM/DD`.
  - `changes`: a list of `{description, component}`.
    - `description`: Markdown, often multi-paragraph in the legacy data.
    - `component`: names which part of the catalog changed. The legacy values (`Mappings`, `Implementation
      Guidelines`, `Control`, `Auditing Guidelines`, `AI-CAIQ`, `LLM Taxonomy Tab`) are free text and have already
      drifted from the section names used elsewhere (e.g. `AI-CAIQ` vs. this spec's `assessment_questionnaire`).
      Recommend constraining `component` to the actual top-level section keys defined in this document (`mappings`,
      `auditing_guidelines`, `components`, `assessment_questionnaire`, etc.) so change entries stay queryable.

Because the legacy `change-log.yaml` spans multiple `significant_version` trees at once (it lists 1.0.0 through
1.1.1 in one file, while this spec's file-naming scheme creates a new directory only on major/minor bumps), it's
worth deciding where a catalog-wide change log should live: duplicated (with each version tree's `catalog.yaml`
`$include`-ing only the entries up to and including its own version), or as a single file outside any specific
`significant_version` directory that every version's `catalog.yaml` references via an absolute `$include` path.

### documentation

The `documentation` section represents an array of objects, each with a `label` and a `content`:

- `label` (required): a unique string identifier describing the documentation element (e.g. `introduction`).
- `content` (required): the corresponding documentation content, in Markdown.

```yaml
documentation:
  - label: introduction
    content:
      $include: introduction.md
```

For CSA, this will notably be used to store the content of the `introduction.md` file that serves to build the first
page of the Excel spreadsheet generated from the `output` section (below) — the `intro` sheet in
`data/aicm/spreadsheet-schema.yaml` consumes exactly this content. A framework with more than one narrative document
(for example, a separate methodology note or a glossary) would add further `{label, content}` entries.

### taxonomy

The `taxonomy` section defines the controlled vocabulary used throughout the catalog — lifecycle stages, control
types, ownership roles, threat categories, and other framework-specific terms. It is the authoritative source for
the closed vocabularies referenced by `prop_definitions` and `applicability` dimensions.

```yaml
taxonomy:
  name: LLM Taxonomy
  categories:
    - title: Lifecycle
      definitions:
        - title: Preparation
          description: This phase lays the foundation for the entire LLM development process ...
          definitions:
            - title: Data Collection
              description: should focus on identifying diverse, sufficiently large, high-quality data sources ...
            - title: Data Curation
              description: ...
        - title: Development
          definitions:
            - ...
    - title: Control Type
      definitions:
        - title: Cloud-Specific
          description: ...
```

Fields:

- `name` (required): the display name of the taxonomy.
- `categories` (required): a list of top-level vocabulary categories (e.g. Lifecycle, Control Type, Threat Category).
  - `title` (required): the category name.
  - `definitions` (required): a list of term definitions within this category.
    - `title` (required): the term name.
    - `description` (optional): the definition text, in Markdown.
    - `definitions` (optional): nested sub-terms, following the same `{title, description, definitions}` shape
      recursively. The legacy taxonomy uses up to two levels of nesting (e.g. Lifecycle → Preparation → Data
      Collection).

### Output (new)

The `output` section describes formatting parameters used by output generation tools — notably the directives
currently stored in `data/aicm/spreadsheet-schema.yaml` and `data/aicm/caiq/submission-schema.yaml` for Excel
generation:

```yaml
output:
  spreadsheet:
    sheets:
      - id: main
        title: AICM
        headers:
          - label: Control Domain
            width: 20
          - label: Control Title
            width: 32
          - label: Control ID
            width: 14
          - label: Control Specification
            width: 50
          - label: Control Type
            width: 20
      - id: caiq
        title: CAIQ Submission
        headers:
          - label: Question ID
            width: 20
          - label: Question
            width: 74
          - label: Service Provider AI-CAIQ Answer
            width: 22
            input:
              required: true
              values: ["Yes", "No", "NA"]
```

Fields:

- `sheets` (required): a list of spreadsheet tabs.
  - `id` (required): a short machine identifier for the sheet (e.g. `main`, `mappings`, `caiq`, `implementation`,
    `auditing`, `change_log`, `ack`).
  - `title` (optional): the display title of the tab.
  - `headers` (required): a list of column definitions, each `{label, width, input?}`.
    - `label`: the column header text. Some legacy columns have an empty `label` reserved for future use.
    - `width`: a numeric width hint for spreadsheet generation.
    - `input` (optional): present on columns meant for data entry rather than display (as in
      `caiq/submission-schema.yaml`, the vendor-facing CAIQ answer template) — `{required: boolean, values:
      string[]}`, i.e. an Excel data-validation dropdown. This is a third, independent occurrence of the same
      "declare a closed vocabulary next to its field" pattern already seen in `applicability.allowed_values` and
      `auditing_guidelines.actors`.

Note that the legacy repository distinguishes the read-only publication schema (`spreadsheet-schema.yaml`, describing
how the catalog itself is rendered to Excel) from a separate submission schema (`caiq/submission-schema.yaml`,
describing the blank template a vendor fills in to answer the CAIQ). Both fit the same `sheets`/`headers` shape shown
above; whether they belong under one `output.spreadsheet` key or two distinct `output` entries (e.g.
`output.spreadsheet` for publication and `output.submission_template` for the vendor-facing form) is an open
question.

### mappings

The `mappings` section of the catalog contains a list of mapping sets, one per target framework. Each mapping set
groups all entries for one target framework under a shared header, so that `target_resource` and framework-level
metadata are stated once rather than repeated on every entry:

```yaml
mappings:
  - target_resource: /catalogs/europa.eu/ai-act/2024/catalog.yaml
    name: EU AI Act
    entries:
      - sources: [A&A-02]
        targets:
          - Article 21 (1)
          - Article 43 (2)
        gap_level: Partial Gap
        analysis: |-
          ...
        addendum: Require annual audits ...
  - target_resource: /catalogs/nist.gov/ai-600-1-rmf/2024/catalog.yaml
    name: NIST AI RMF + NIST AI 600-1
    note: NIST AI 600-1 and AI RMF are focused only on AI and genAI ...
    entries:
      - ...
```

In a `catalog.yaml` file, the current framework is the implicit source. `source_resource` can be stated explicitly
when needed (e.g. in a reverse-mapping file). The YAML structure takes inspiration from the legacy CCM repository
with some important differences:

- The destination mapping framework is referenced by a fully qualified reference that must correspond to an existing catalog in the SCC.
- The `gap_level` field retains the CSA gap vocabulary: `No Gap`, `Partial Gap`, and `Full Gap`.
- More than one control can be specified as the source of a mapping via the `sources` list.

Fields at the mapping-set level:

- `target_resource` (required): fully qualified reference to the destination catalog.
- `source_resource` (optional): fully qualified reference to the source catalog. Defaults to the enclosing catalog.
- `name` (optional): human-readable name of the target framework.
- `note` (optional): free-text note providing context for the mapping set (e.g. scope limitations).
- `entries` (required): the list of individual mapping entries.

Each entry contains:

- `sources`: a list of component references that belong to `source_resource`.
- `targets`: a list of component references that belong to `target_resource`.
- `gap_level`: the CSA gap vocabulary (see below).
- `analysis` (optional), `addendum` (optional): as in the legacy CCM YAML format.

Based on `data/aicm/mappings/EU_AI_ACT/mappings.yaml` and `data/aicm/mappings/NIST_800_171/mappings.yaml`, a legacy
mapping entry currently looks like:

```yaml
- control_id: A&A-02
  references:
    - Article 21 (1)
    - Article 43 (2)
    - Article 43 (3)
    - Article 93 (1)
  gap_level: Partial Gap
  analysis: |-
    For A&A-02: Conduct independent audit and assurance assessments according to relevant standards at least annually.
    This is partially covered by EU AI Act with: ...
  addendum: Require annual audits, independent post-market monitoring, reference to recognized audit or assurance standards.
```

which maps onto the new fields as `control_id` → a single-element `sources`, `references` → `targets`, and `gap_level`
carries over unchanged. `analysis` (a narrative rationale, ranging from a short label like "Full Alignment" for a
`No Gap` case to several paragraphs) and `addendum` (a short, actionable recommendation, or `N/A`) are also carried
over unchanged. Note that the legacy `analysis` field already shows the kind of free-text drift a validated
`gap_level` enum is meant to prevent — the same "fully aligned" case is recorded verbatim as both "Full Alignment"
and "Full Aligned" for different controls in the same file.

Not every legacy `references` entry is a formal component identifier — many EU AI Act citations are ranges or
compound clause references (e.g. `Article 43 (2 - 4)`, `Annex VI (1 - 4)`) that do not correspond one-to-one with a
component `id` in any existing `catalog.yaml`. If `targets` is required to hold real component references, mappings
of this kind cannot be authored until the target framework (here, the EU AI Act) is itself modeled as a full
`catalog.yaml` with matching component granularity — which, for many of CSA's current external mapping targets, does
not yet exist in the SCC. This is a practical bootstrapping dependency worth resolving before requiring `targets` to
be strict component references: either the target framework must be authored first, or `targets` needs to tolerate
free-text citations until it is.

CSA defines the following `gap_level` values:

- **No Gap**: The source requirement is fully covered by the target framework.
- **Partial Gap**: The source requirement is partially covered — some aspects are addressed by the target but others are not.
- **Full Gap**: The source requirement has no coverage in the target framework.

Per the file-splitting mechanism, a mapping subtree carries its own `acknowledgments.yaml` alongside its
`mappings.yaml` (e.g. `data/aicm/mappings/EU_AI_ACT/`), `$include`-ed into the parent catalog — this is the file
splitting mechanism from the earlier section already at work for mappings in the legacy repository.

### Reverse-mappings

The Cloud Security Alliance describes a **reverse-mapping** as a mapping where the CCM (or AICM) is the target of the mapping instead of being the source of the mapping. In the SCC these reverse mappings will not be placed in the same path as the direct mapping but in the the path that corresponds to the source framework. 

To illustrate this let's look at an example:

If we have a direct mapping from the CCM to NIST SP800-53, it could be placed in 
`catalogs/cloudsecurityalliance.org/ccm/4.1/mappings/nist-sp800-53/mapping.yaml`
and that file would be included in `catalogs/cloudsecurityalliance.org/ccm/4.1/catalog.yaml` using an `$include` 
statement.

However, the corresponing reverse mapping from NIST SP800-53 to CCM would be placed in
`catalogs/nist.gov/sp800-53/rev5/mappings/ccm-4.1/mapping.yaml`
and that file would be included in `catalogs/nist.gov/sp800-53/rev5/catalog.yaml` using an `$include` statement.

### Other sections

The approach presented here allows to extend the catalog with other concerns in the future. 

One gap worth flagging explicitly: the legacy repository's `spreadsheet-schema.yaml` defines an `implementation`
sheet (implementation guidelines per actor, structurally identical to `auditing_guidelines` — `Shared`, `MP`, `OSP`,
`AP`, `AIC`, `CSP` columns) and the change log records recurring "Implementation Guidelines" updates, but no
directory for this content is visible in the current AICM dataset layout and no corresponding section exists yet in
this specification. If implementation guidelines are in scope for the SCC (as the spreadsheet schema and change log
suggest they are), we'd propose an `implementation_guidelines` section mirroring `auditing_guidelines` exactly,
with the same `name` (optional), `actors`, and `guidelines` fields — where `guidelines` is a list of
`{control_id, entries: [{actor, content}]}`, reusing the same `actors` vocabulary already declared for auditing
where the two use the same roles.

## Continuous Integration (CI)

When somebody updates the SCC through github, an automated process should validate any changes made to the repository 
and provide as much feedback as possible to the user in case of an error. This will be the primary goal of the CI
system at first. 

The following checks should be executed:

- The files in the `catalogs/` path all have correctly formed names.
- The YAML files are correctly formed.
- All `$include` directives are valid.
- The structure of the YAML catalog follows a correct schema.
- All component references are valid.
- There are no duplicate component ids.


Schema information will ideally be provided as JSON Schema since YAML and JSON are structurally equivalent, 
[JSON Schema](https://json-schema.org/) can validate the YAML content directly.
