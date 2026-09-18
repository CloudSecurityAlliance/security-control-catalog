# AICM → ISO 42001 Mapping: Unresolved References

This document records the 50 iso42001 references from the source mapping
(`cloud-controls-matrix/data/aicm/mappings/ISO_IEC_42001_2023/mappings.yaml`)
that could not be resolved during the rebuild of
`frameworks/cloudsecurityalliance.org/aicm/1.1/mappings/iso-iec-42001-2023/mappings.yaml`.

References are split into two groups: **legitimate source data quality issues**
(unresolvable regardless of parser improvements) and **fixable format variants**
(could be resolved with a smarter extraction script).

---

## Legitimate source data quality issues (20 refs)

### Informative annexes — not part of the normative catalog (4 refs)

Annexes C and D of ISO 42001 are informative (guidance only) and are therefore
not included in the catalog. References to them cannot be resolved.

| Control | Extracted ID | Source text |
|---------|-------------|-------------|
| GRC-05 | `C.2.10` | `42001: C.2.10 (Security)` |
| GRC-05 | `D.2` | `42001: D.2 (Integration of AI management system with other management system standards)` |
| STA-01 | `D.2` | `42001: D.2 - Integration of AI management system with other management system standards` |
| STA-09 | `D.2` | `42001: D.2 - Integration of AI management system with other management system standards` |

### Non-existent sub-clauses — source cites granularity beyond what ISO 42001 defines (14 refs)

The source mapping references sub-clauses that do not exist in the standard.

| Control | Extracted ID | Source text | Issue |
|---------|-------------|-------------|-------|
| A&A-04 | `8.2.1` | `42001: 8.2.1(a) Compliance with legal and regulatory requirements` | Clause 8.2 has no sub-clauses |
| CCC-06 | `6.2.3` | `42001: 6.2.3 – Risk treatment` | Clause 6.2 is a leaf node |
| CCC-06 | `6.2.6` | `42001: 6.2.6 – Operation & monitoring` | Clause 6.2 is a leaf node |
| DSP-15 | `6.3.2` | `42001: 6.3.2 – AI control planning must consider environment sensitivity` | Clause 6.3 has no sub-clauses |
| I&S-06 | `6.3.2` | `42001: 6.3.2 – Planning of AI-specific controls` | Clause 6.3 has no sub-clauses |
| I&S-06 | `8.2.2` | `42001: 8.2.2 – Operational control` | Clause 8.2 has no sub-clauses |
| IAM-18 | `8.5` | `42001: 8.5 – Operational Control of AI Systems` | ISO 42001 clause 8 only goes to 8.4 |
| IAM-18 | `8.6` | `42001: 8.6 – AI System Access Control` | ISO 42001 clause 8 only goes to 8.4 |
| AIS-09 | `A8.26` | `42001: A8.26 – Application security requirements` | Annex A has no clause 8.26 |
| GRC-15 | `B.8.2.1` | `42001: B.8.2.1 Compliance with legal and regulatory requirements` | B.8.2 has no sub-clauses |
| STA-11 | `A.8.2.2` | `42001: A.8.2.2 Operational planning and control` | A.8.2 has no sub-clauses |
| STA-11 | `A.8.3.1` | `42001: A.8.3.1 Data governance` | A.8.3 has no sub-clauses |

### Vague or ambiguous references (2 refs)

| Control | Extracted | Source text | Issue |
|---------|-----------|-------------|-------|
| BCR-02 | `All` | `42001: All A.10 (to ensure feedback of stakeholders on risks)` | "All" qualifier — not a resolvable ID |
| IPY-03 | `Annex` | `42001: Annex A` | Entire annex cited with no specific clause |

---

## Fixable format variants (30 refs)

These references could be resolved with improved extraction logic.

### `Clause X.Y` prefix (16 refs)

The source prefixes section numbers with the word "Clause". Stripping it yields
a valid ID in every case.

| Control | Extracted | Correct ID | Source text |
|---------|-----------|-----------|-------------|
| AIS-01 | `Clause` | `A.6` | `42001: Clause A.6` |
| CCC-01 | `Clause` | `6.3` | `42001: Clause 6.3 Planning changes` |
| CCC-01 | `Clause` | `8.1` | `42001: Clause 8.1 Operational planning and control` |
| CCC-03 | `Clause` | `6.3` | `42001: Clause 6.3 Planning of changes` |
| CCC-03 | `Clause` | `8.1` | `42001: Clause 8.1 Operational planning and control` |
| CCC-04 | `Clause` | `8.1` | `42001: Clause 8.1 Operational planning and control` |
| CCC-05 | `Clause` | `8.1` | `42001: Clause 8.1 Operational planning and control` |
| CCC-06 | `Clause` | `6.3` | `42001: Clause 6.3 Planning of changes` |
| CCC-06 | `Clause` | `8.1` | `42001: Clause 8.1 Operational planning and control` |
| CCC-07 | `Clause` | `9.1` | `42001: Clause 9.1 - monitoring including deviating changes from baseline` |
| CCC-07 | `Clause` | `7.4` | `42001: Clause 7.4 - for notification of deviated changes` |
| CCC-08 | `Clause` | `6.3` | `42001: Clause 6.3 Planning of changes` |
| CCC-08 | `Clause` | `8.1` | `42001: Clause 8.1 Operational planning and control` |
| CCC-08 | `Clause` | `10.2` | `42001: Clause 10.2 Nonconformity and corrective action` |
| CCC-09 | `Clause` | `6.3` | `42001: Clause 6.3 Planning of changes` |
| CCC-09 | `Clause` | `8.1` | `42001: Clause 8.1 Operational planning and control` |
| CCC-09 | `Clause` | `10.2` | `42001: Clause 10.2 Nonconformity and corrective action` |

### Missing dot separator (2 refs)

| Control | Extracted | Correct ID | Source text |
|---------|-----------|-----------|-------------|
| AIS-09 | `A7.6` | `A.7.6` | `42001: A7.6 – Data preparation` |
| AIS-09 | `B6.2.3` | `B.6.2.3` | `42001: B6.2.3 Technical measures for AI reliability and resilience` |

### Slash-separated dual references (3 refs)

Each reference encodes two sections separated by `/`. Both sides resolve to valid IDs.

| Control | Extracted | Correct IDs | Source text |
|---------|-----------|------------|-------------|
| TVM-04 | `A.6.2.3/B.6.2.3` | `A.6.2.3`, `B.6.2.3` | `42001: A.6.2.3/B.6.2.3 - Documentation of AI system design...` |
| TVM-04 | `A/6.2.6/B.6.2.6` | `A.6.2.6`, `B.6.2.6` | `42001: A/6.2.6/B.6.2.6 - AI system operation and monitoring` |
| TVM-04 | `A.7.2/B.7.2` | `A.7.2`, `B.7.2` | `42001: A.7.2/B.7.2 - Data for development and enhancement of AI system` |

### `ISO/IEC 42001:2023 - section` format (7 refs)

The source uses the full standard name as a prefix instead of the short `42001:` form.
The regex matched `2023` from the year instead of the trailing section number.

| Control | Extracted | Correct ID | Source text |
|---------|-----------|-----------|-------------|
| I&S-01 | `2023` | `B.2.2` | `ISO/IEC 42001:2023 - B.2.2` |
| I&S-01 | `2023` | `8.3.1` | `ISO/IEC 42001:2023 - 8.3.1` |
| I&S-01 | `2023` | `9.1` | `ISO/IEC 42001:2023 - 9.1` |
| I&S-01 | `2023` | `10.1` | `ISO/IEC 42001:2023 - 10.1` |
| I&S-02 | `2023` | `B.4.2` | `ISO/IEC 42001:2023 - B.4.2` |
| I&S-05 | `2023` | _(no mapping)_ | `ISO/IEC 42001:2023 - No mapping` |
| I&S-08 | `2023` | `B.6.2.3` | `ISO/IEC 42001:2023 - B.6.2.3` |
| I&S-08 | `2023` | `6.1.2` | `ISO/IEC 42001:2023 Clause 6.1.2;` |

### Other format anomalies (2 refs)

| Control | Extracted | Issue | Source text |
|---------|-----------|-------|-------------|
| A&A-06 | `10.2:` | Trailing colon | `42001: 10.2: Non-conformity and Corrective action` |
| DCS-10 | `42001:` | Doubled prefix in source | `42001: 42001: 8.1 Operational Planning and Control` |
