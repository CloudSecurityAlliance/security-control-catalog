# Contributing to the Security Control Catalog

Thank you for your interest in contributing. This guide explains how to propose changes, whether you are fixing a typo, correcting a mapping, or adding an entirely new framework.

No prior experience with Git or GitHub is required to follow this guide. Technical terms are explained as they come up.

## What you can contribute

- **Corrections** — fixing an incorrect mapping, a wrong control ID, or an inaccurate gap level.
- **New mappings** — adding a mapping between an existing catalog and a framework not yet covered.
- **New catalogs** — adding a framework that is not yet in the repository.
- **Documentation** — improving the guides in the `docs/` folder.

If you are unsure whether your contribution is appropriate, open an **Issue** first (see below) and describe what you would like to add or change. This avoids wasted effort if there is a reason the change should not be made.

## Step 1 — Create a GitHub account

If you do not already have one, sign up for a free account at [github.com](https://github.com).

## Step 2 — Open an Issue (recommended for larger changes)

An **Issue** is a discussion thread attached to the repository. Before making significant changes, it is a good idea to describe what you want to do and why, so maintainers can give early feedback.

To open an Issue:
1. Go to the repository's **Issues** tab.
2. Click **New issue**.
3. Describe the change you have in mind.

For small corrections (typos, obvious errors), you can skip this step and go straight to making the change.

## Step 3 — Fork the repository

A **fork** is your own personal copy of the repository, hosted on GitHub under your account. You make changes in your fork without affecting the original repository.

1. Click the **Fork** button at the top-right of the repository page.
2. GitHub will create a copy at `github.com/<your-username>/security-control-catalog`.

## Step 4 — Make your changes

### For simple changes (editing one or two files)

GitHub has a built-in file editor you can use directly in your browser — no software to install.

1. Navigate to the file you want to edit in your fork.
2. Click the **pencil icon** (Edit this file) in the top-right corner of the file view.
3. Make your changes in the editor.
4. When done, scroll down to the **Commit changes** section, write a short description of what you changed, and click **Commit changes**.

### For larger changes (adding a catalog or multiple files)

Larger contributions are easier to make with a local copy of the repository on your computer. This requires [Git](https://git-scm.com/) to be installed. The general steps are:

1. **Clone** your fork to your computer: `git clone https://github.com/<your-username>/security-control-catalog`
2. Create a new **branch** — a branch is an isolated workspace for your changes, so your work stays separate from the main content until it is reviewed: `git checkout -b my-contribution`
3. Make your changes using any text editor.
4. **Stage** and **commit** your changes — this saves a snapshot of your work: `git add .` then `git commit -m "Short description of my change"`
5. **Push** your branch back to GitHub: `git push origin my-contribution`

For guidance on the YAML format used in catalogs and mappings, see [`docs/STRUCTURE.md`](docs/STRUCTURE.md) and [`docs/MAPPINGS.md`](docs/MAPPINGS.md).

## Step 5 — Submit a Pull Request

A **Pull Request** (PR) is a proposal to merge your changes into the main repository. Maintainers will review it, ask questions or request adjustments, and eventually accept it.

1. Go to your fork on GitHub.
2. GitHub will usually show a banner saying your branch is ahead of the original — click **Compare & pull request**.
3. Write a short title and description explaining what you changed and why.
4. Click **Create pull request**.

## Step 6 — Automatic validation

When you open a pull request, an automated check runs immediately. It validates the structure of all catalog and mapping files and reports any errors directly on the pull request page as comments pinned to the relevant lines.

If the check fails, read the error messages, correct the issues in your fork (by editing the files again), and the check will re-run automatically. You do not need to close and re-open the pull request.

## Step 7 — Review and merge

A maintainer will review your pull request. They may leave comments or ask for clarifications. Once the contribution is approved and the automated check passes, the maintainer will merge it into the repository.

---

## A note on the file format

Catalogs and mappings are written in [YAML](https://yaml.org/), a human-readable text format. YAML is sensitive to indentation — each level of nesting must be indented consistently (the repository uses 2 spaces). An indentation mistake can make a file unreadable, but the automated validator will catch it and tell you which line to look at.

If you are new to YAML, the GitHub web editor highlights syntax errors in real time, which makes it a safe place to start.
