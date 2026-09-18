This section explains the AICM V1.1 spreadsheet structure and describes its components.

I. Structure
============

The AICM V1.1 spreadsheet includes nine tabs:

* Introduction
* AICM Version 1.1
* Implementation Guidelines (These are implementation recommendations and best practices that are not to be taken as exhaustive)
* Auditing Guidelines (These are auditing (self-auditing or 3rd party) recommendations and best practices that are not to be taken as exhaustive)
* AICM Scope Applicability (Mappings)
* AI Consensus Assessments Initiative Questionnaire (AI-CAIQ)
* LLM Taxonomy
* Acknowledgments
* Change Log

II. Components Description
==========================

a. Taxonomy
-----------

It includes the LLM/GenAI service threat taxonomy relevant to the AI Control Framework

It includes the categorization and definitions of:

* Assets
* Lifecycle
* Threat Category
* Control Type
* Control Ownership

b. AICM Controls
----------------

This is the core of the AICM V1.1, It includes 247 controls structured in 18 domains.

Each control is described by a:

* Control Domain: the name of the domain to which the control pertains.
* Control Title: the title of the control.
* Control ID: the control identifier.
* Control Specification: the requirement(s) description of the control.

In addition, this tab includes the following sections (groups of columns)

### Typical Control Applicability and Ownership:

This group of columns describes the typical applicability of controls across the service supply chain to the four 
layers of GenAI/LLM service delivery models: GenAI Ops/Processing Infrastructure (e.g., cloud computing), the 
Model, the Orchestrated Service, and the GenAI Application. Additionally, the section explores the typical 
SSRM-based (Shared Security Responsibility Model) allocation of responsibilities for implementing a given AICM 
control between the actors of the service supply chain, including the customer. The matrix clarifies if a 
control’s responsibility should be “CSP-Owned,” “MP-Owned,” “OSP-Owned,” “AIC-Owned,” “AP-Owned,” or “Shared.”

IMPORTANT NOTE: Both the control ownership attributions and applicability to the service model/layer 
(Cloud/GenAIOps - Model - Orchestrated Service - AI-Service) are meant to represent a high-level simplification. 
The AICM user should revise those attributions depending on the contractually agreed SSRM for the specific 
LLM/GenAI services environment.

### Architectural Relevance - AI Stack Components:

This group of columns indicates the architectural relevance of each AICM control per Gen-AI/LLM service stack 
component from the perspective of the CSA AI Reference Model. The section focuses on components, including 
physical, network, compute, storage, application, and data.
The “relevance box” associated with each component is marked as “TRUE” if the control is relevant to a component 
and “FALSE” if it is not.

IMPORTANT NOTE: The architectural relevance is meant to represent a high-level simplification. The AICM user 
should revise those attributions depending on its specific environment and technologies used.

### Organizational Relevance:

This group of columns indicates the relevance between each AICM control and its implementation by the respective 
GenAI relevant functions within an organization. The functions included are: Cybersecurity, Internal Audit, 
Architecture Team, Software Development Team, Operations, Legal/Privacy, Governance/Risk/Control, Supply Chain 
Management, and Human.
The “relevance box” associated with each component is marked as “TRUE” if the control is relevant to a component 
and “FALSE” if it is not.

IMPORTANT NOTE: The organizational relevance is meant to represent a high-level simplification. The user of the 
AICM should revise those attributions depending on the specific environment and organizational structure.

IMPORTANT NOTE: No legal advice is provided in the AICM or its associated documents.

c. AICM Scope Applicability (Mappings)
--------------------------------------

This tab includes the mappings between AICM V1.1 and numerous standards (AIUC-1, NIST AI 600-1 and NIST AI RMF, BSI AIC4 Catalogue, ISO 42001(complemented by ISO 27001 and 27002*)) and regulations (EU AI Act) control sets relevant to AI systems operating in cloud environments.

For each standard, AICM V1.1 is mapped to include the following three columns:

### Control Mapping

The indication of which control(s) in the target standard (e.g., AIUC-1, NIST AI 600-1 and NIST AI RMF, BSI AIC4, ISO 42001 (complemented by ISO 27001 and 27002*), etc.) corresponds to the AICM control.

### Gap Level

The level of gap a control (or controls) in the target standard has when compared with the AICM control. The gap levels used are:

* No Gap: In case of full correspondence.
* Partial Gap: If the control(s) in the target standard does not fully satisfy the corresponding AICM control’s requirements.
* Full Gap: If there is no control in the target standard to fulfill the corresponding AICM control’s requirements.

### Addendum

The addendum column describes the suggested compensating control that organizations must implement to cover the gap between 
the control in the target standard and the corresponding AICM control.

\* Please note that ISO/IEC 42001 Annex A.2.3 explicitly encourages alignment with existing ISO 27001/27002 policies. ISO 42001 is designed to
  complement these frameworks, not replace them.

This mapping accounts for two scenarios:
A) If your Organization: ISO 42001 compliant only - Gap Classification: Partial Gaps indicate where 42001 alone doesn't fully cover the AICM control.
B) If your organization: ISO 27001/27002 + 42001 compliant, then many Partial Gaps are already addressed by your existing controls; these show as No Gap.
  
Example: A&A-01 shows "No Gap" when ISO 27001/27002 coverage is considered, as organizations with mature information security programs already
satisfy these requirements through existing certifications.

\*\* Please note: Regarding the 'AICM to NIST AI RMF & AI 600-1' Mapping: The AICM is a set of security controls for AI systems that operate on the cloud, thus including infrastructure security controls as well (CCM v4.1 controls).  NIST AI 600-1 and AI RMF are focused only on AI and genAI. 
The gaps identified that fall outside the scope of these 2 NIST frameworks, are expected to be covered by other NIST frameworks like NIST SP 800-53, etc.

\*\*\* Please note: AIUC-1 does not cover non-AI risks that are already addressed by broader frameworks and regulations such as SOC 2, ISO 27001, or GDPR. Organizations are expected to manage compliance with these frameworks separately.

d. AI Consensus Assessments Initiative Questionnaire (AI-CAIQ)
--------------------------------------------------------------

This tab includes the questionnaire associated with AICM V1.1 controls, commonly known as AI-CAIQ. The AI-CAIQ 
consists of 320 questions structured in the 18 domains of the AICM. Each question is described in the following 
manner:

* Question ID: the questions identifier.
* Question: the description of the question.

IMPORTANT NOTE: The AI-CAIQ version in this spreadsheet is NOT meant to be used in lieu of submitting 
self-assessments (AI-STAR Level 1) into the STAR Registry. The AI-CAIQ document that can be submitted for 
self-assessment in the STAR registry, is the one that is downloaded as a separate document of this bundle.

e. Acknowledgments
------------------

This tab acknowledges the members (employees and volunteers) who contributed to the AICM V1.0’s and its v1.1 update.

