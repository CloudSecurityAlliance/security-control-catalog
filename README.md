# Security Control Catalog (SCC)

A machine-readable repository of cybersecurity and AI security control frameworks, maintained by the [Cloud Security Alliance](https://cloudsecurityalliance.org/).

Each framework (CCM, AICM, ISO 27001, EU AI Act, BSI AI-C4, etc.) is stored as a structured YAML catalog under `catalogs/`. Mappings between frameworks are co-located with the catalog that acts as the source.

## Repository layout

```
catalogs/
  <organization>/
    <framework>/
      <version>/
        catalog.yaml        ← framework controls
        mappings/
          <target>/
            mappings.yaml   ← mapping to another framework
docs/
  STRUCTURE.md              ← catalog format specification
  MAPPINGS.md               ← how to create and edit mappings
  VALIDATIONS.md            ← description of all validation checks
tools/
  catalog-validator.rb      ← validates all catalogs and mappings
schema/
  catalog.schema.json       ← JSON Schema for catalog.yaml
```

## Validation

Every pull request is validated automatically via GitHub Actions. Errors are reported as inline annotations on the diff. See [docs/VALIDATIONS.md](docs/VALIDATIONS.md) for a full description of all checks performed.

### Running the validator locally (optional)

The validator requires [Ruby](https://www.ruby-lang.org/) (3.x) and [Bundler](https://bundler.io/). Once both are installed, install the dependencies and run:

```
bundle install
bundle exec ruby tools/catalog-validator.rb
```

Errors are reported with the file name and line number of the offending entry.

### Running the tests (optional)

The tools have an [RSpec](https://rspec.info/) test suite. With Ruby and Bundler installed, run:

```
bundle exec rspec tools/spec/
```


