# Security Control Catalog (SCC)

The [Cloud Security Alliance](https://cloudsecurityalliance.org/) Security Controls 
Catalog (SCC) is intended to become a living, open-source, machine-readable security controls 
catalog that provides a unified and authoritative source of security requirements across 
technologies, standards, regulations, and implementation environments. Its initial technical 
foundation is the CSA AI Controls Matrix (AICM), with the SCC expected to evolve over time 
into a broader catalog supporting interoperability, automation, governance, and mapping across 
multiple security and regulatory frameworks.

## Repository layout

The SCC lives in the `catalog/` directory. It references other control frameworks, security requirements and 
regulations which are stored in the `frameworks/` directory.

Mappings between frameworks are co-located with the catalog that acts as the source of the mapping.

This repository has the following structure:

```
catalog/
  cloudsecurityalliance.org/
    scc/
      <version>/
        catalog.yaml        ← scc controls
        mappings/
          <target>/
            mappings.yaml   ← mapping to another framework
frameworks/
  <organization>/
    <framework>/
      <version>/
        catalog.yaml        ← external framework controls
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


