# Book Structure Configurations

This directory contains YAML files that define the structure of exported LaTeX/PDF documents (books).

## Overview

Each YAML file defines:
- **Book metadata** (title, author, work_id linking to database)
- **Document structure** (ordered list of chapters and sections)
- **Export options** for the main collation content
- **Document-level LaTeX settings**

## Structure Types

### `chapter`
A markdown file converted to LaTeX via `MarkdownToLatexConverter`.

```yaml
- type: chapter
  file: "Chapter-Name.md"
  title: "Chapter Title"  # Optional: overrides markdown heading
  latex_options:
    numbering: false      # Optional: disable chapter numbering
```

### `main`
The critical edition text with apparatus, exported via `LatexExporter` using the `work_id`.

```yaml
- type: main
  title: "Text and Critical Apparatus"
  export_options:
    script: iast
    include_apparatus: true
    # ... other LatexExporter options
```

### `frontmatter`
Special front matter sections.

```yaml
- type: frontmatter
  content: title_page     # or: dedication, preface, acknowledgments, toc
```

### `backmatter`
Special back matter sections.

```yaml
- type: backmatter
  content: bibliography   # or: indices, appendices
```

## Creating a New Book Structure

1. Copy `_template.yml` to a new file (e.g., `my_edition.yml`)
2. Update the `work_id` to match your Work record in the database
3. Set the `chapters_dir` to point to your markdown files
4. Define the `structure` with your chapters in order
5. Customize `export_options` and `document_options` as needed

## File Naming Convention

- Use lowercase with underscores: `work_name_edition.yml`
- The filename should be descriptive of the work

## Usage

These YAML files are consumed by the book compilation service to:
1. Generate a master LaTeX document
2. Convert markdown chapters to LaTeX
3. Insert the main collation export (without preamble/postamble)
4. Compile to PDF with proper bibliography handling
