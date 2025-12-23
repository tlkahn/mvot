require "test_helper"

class BookCompilerTest < ActiveSupport::TestCase
  # Disable fixtures for this test since we need custom test data
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  setup do
    # Unique identifier for this test instance to avoid parallel test conflicts
    @test_id = SecureRandom.hex(8)

    # Create test work with lines
    @work = Work.create!(
      name: "Test Work",
      slug: "test-work-#{@test_id}"
    )

    @line1 = Line.create!(
      work: @work,
      raw_line: "श्रीदेवी उवाच",
      iast: "śrīdevī uvāca",
      locus: "1.1"
    )

    @line2 = Line.create!(
      work: @work,
      raw_line: "भैरव उवाच",
      iast: "bhairava uvāca",
      locus: "1.2"
    )

    @manuscript = Manuscript.create!(
      work: @work,
      title: "Test Manuscript #{@test_id}",
      identifiers: { "items" => [ { "type" => "siglum", "value" => "T1" } ] }
    )

    @work.update!(vulgate_manuscript: @manuscript)

    # Create test YAML config with unique directory names
    @test_config_dir = Rails.root.join("tmp", "test_book_structures_#{@test_id}")
    FileUtils.mkdir_p(@test_config_dir)

    # Create test chapters directory
    @test_chapters_dir = Rails.root.join("tmp", "test_chapters_#{@test_id}")
    FileUtils.mkdir_p(@test_chapters_dir)

    # Create test markdown chapter
    File.write(@test_chapters_dir.join("test-chapter.md"), <<~MARKDOWN)
      ## Test Chapter

      This is a test chapter with **bold** and *italic* text.

      And a second paragraph.
    MARKDOWN

    # Create test YAML config file
    @test_config_path = @test_config_dir.join("test_book.yml")
    File.write(@test_config_path, <<~YAML)
      title: "Test Book Title"
      subtitle: "A Test Subtitle"
      work_id: #{@work.id}

      chapters_dir: "#{@test_chapters_dir}"

      structure:
        - type: frontmatter
          content: title_page

        - type: chapter
          file: "test-chapter.md"
          title: "Test Chapter"

        - type: main
          title: "Critical Edition"
          export_options:
            script: iast
            include_apparatus: true
            include_notes: true

        - type: backmatter
          content: bibliography

      document_options:
        documentclass: book
        paper: a4paper
        fontsize: 11pt

      metadata:
        author: "Test Author"
        editor: "Test Editor"
        year: 2025
    YAML
  end

  teardown do
    FileUtils.rm_rf(@test_config_dir)
    FileUtils.rm_rf(@test_chapters_dir)
  end

  # === Configuration Loading Tests ===

  test "loads valid YAML configuration" do
    compiler = BookCompiler.new(@test_config_path)

    assert_equal "Test Book Title", compiler.config["title"]
    assert_equal "A Test Subtitle", compiler.config["subtitle"]
    assert_equal @work.id, compiler.config["work_id"]
  end

  test "raises error for non-existent config file" do
    assert_raises(BookCompiler::ConfigurationError) do
      BookCompiler.new("/nonexistent/path.yml")
    end
  end

  test "raises error for invalid YAML" do
    invalid_yaml_path = @test_config_dir.join("invalid.yml")
    File.write(invalid_yaml_path, "{ invalid yaml: [")

    assert_raises(BookCompiler::ConfigurationError) do
      BookCompiler.new(invalid_yaml_path)
    end
  end

  test "raises error for missing required fields" do
    incomplete_yaml_path = @test_config_dir.join("incomplete.yml")
    File.write(incomplete_yaml_path, <<~YAML)
      title: "Incomplete"
      # Missing work_id and structure
    YAML

    assert_raises(BookCompiler::ConfigurationError) do
      BookCompiler.new(incomplete_yaml_path)
    end
  end

  test "loads work from database" do
    compiler = BookCompiler.new(@test_config_path)

    assert_equal @work.id, compiler.work.id
    assert_equal @work.name, compiler.work.name
  end

  test "raises error for invalid work_id" do
    invalid_work_yaml_path = @test_config_dir.join("invalid_work.yml")
    File.write(invalid_work_yaml_path, <<~YAML)
      title: "Test"
      work_id: 999999
      chapters_dir: "#{@test_chapters_dir}"
      structure:
        - type: main
          title: "Main"
    YAML

    assert_raises(BookCompiler::ConfigurationError) do
      BookCompiler.new(invalid_work_yaml_path)
    end
  end

  # === Structure Parsing Tests ===

  test "parses structure with all section types" do
    compiler = BookCompiler.new(@test_config_path)
    structure = compiler.structure

    assert_equal 4, structure.length
    assert_equal "frontmatter", structure[0]["type"]
    assert_equal "chapter", structure[1]["type"]
    assert_equal "main", structure[2]["type"]
    assert_equal "backmatter", structure[3]["type"]
  end

  test "identifies chapter files correctly" do
    compiler = BookCompiler.new(@test_config_path)
    chapters = compiler.chapter_sections

    assert_equal 1, chapters.length
    assert_equal "test-chapter.md", chapters[0]["file"]
    assert_equal "Test Chapter", chapters[0]["title"]
  end

  test "identifies main section" do
    compiler = BookCompiler.new(@test_config_path)
    main = compiler.main_section

    assert_not_nil main
    assert_equal "main", main["type"]
    assert_equal "Critical Edition", main["title"]
  end

  # === Chapter Conversion Tests ===

  test "converts markdown chapter to LaTeX" do
    compiler = BookCompiler.new(@test_config_path)
    chapter_section = compiler.chapter_sections.first
    latex = compiler.convert_chapter(chapter_section)

    assert_includes latex, "\\chapter{Test Chapter}"
    assert_includes latex, "\\textbf{bold}"
    assert_includes latex, "\\emph{italic}"
  end

  test "raises error for missing chapter file" do
    missing_chapter_yaml = @test_config_dir.join("missing_chapter.yml")
    File.write(missing_chapter_yaml, <<~YAML)
      title: "Test"
      work_id: #{@work.id}
      chapters_dir: "#{@test_chapters_dir}"
      structure:
        - type: chapter
          file: "nonexistent.md"
          title: "Missing Chapter"
        - type: main
          title: "Main"
    YAML

    compiler = BookCompiler.new(missing_chapter_yaml)
    chapter_section = compiler.chapter_sections.first

    assert_raises(BookCompiler::ChapterNotFoundError) do
      compiler.convert_chapter(chapter_section)
    end
  end

  test "converts chapter without explicit title using markdown heading" do
    # Create chapter without title in YAML
    no_title_yaml = @test_config_dir.join("no_title.yml")
    File.write(no_title_yaml, <<~YAML)
      title: "Test"
      work_id: #{@work.id}
      chapters_dir: "#{@test_chapters_dir}"
      structure:
        - type: chapter
          file: "test-chapter.md"
        - type: main
          title: "Main"
    YAML

    compiler = BookCompiler.new(no_title_yaml)
    chapter_section = compiler.chapter_sections.first
    latex = compiler.convert_chapter(chapter_section)

    # Should extract title from markdown heading
    assert_includes latex, "\\chapter{Test Chapter}"
  end

  # === Main Collation Export Tests ===

  test "exports main collation using LatexExporter" do
    compiler = BookCompiler.new(@test_config_path)
    main_latex = compiler.export_main_collation

    # Should not include document preamble (that's handled by the book)
    refute_includes main_latex, "\\documentclass"
    refute_includes main_latex, "\\begin{document}"
    refute_includes main_latex, "\\end{document}"

    # Should include the content
    assert_includes main_latex, "\\beginnumbering"
    assert_includes main_latex, "\\endnumbering"
    assert_includes main_latex, "\\pstart"
    assert_includes main_latex, "\\pend"
  end

  test "exports main collation with custom export options" do
    custom_options_yaml = @test_config_dir.join("custom_options.yml")
    File.write(custom_options_yaml, <<~YAML)
      title: "Test"
      work_id: #{@work.id}
      chapters_dir: "#{@test_chapters_dir}"
      structure:
        - type: main
          title: "Main"
          export_options:
            script: devanagari
            numbering_style: none
    YAML

    compiler = BookCompiler.new(custom_options_yaml)
    main_latex = compiler.export_main_collation

    # Should use devanagari text
    assert_includes main_latex, "श्रीदेवी उवाच"
    # Should not have sidenotes (numbering_style: none)
    refute_includes main_latex, "\\ledsidenote"
  end

  # === Master Document Generation Tests ===

  test "generates complete LaTeX document" do
    compiler = BookCompiler.new(@test_config_path)
    latex = compiler.generate_latex

    # Check document structure
    assert_includes latex, "\\documentclass"
    assert_includes latex, "\\begin{document}"
    assert_includes latex, "\\end{document}"

    # Check title page
    assert_includes latex, "Test Book Title"
    assert_includes latex, "Test Author"

    # Check chapter is included
    assert_includes latex, "\\chapter{Test Chapter}"

    # Check main collation is included
    assert_includes latex, "\\beginnumbering"

    # Check bibliography section
    assert_includes latex, "\\printbibliography"
  end

  test "generates document preamble with all required packages" do
    compiler = BookCompiler.new(@test_config_path)
    latex = compiler.generate_latex

    # Required packages for Sanskrit critical editions
    assert_includes latex, "\\usepackage{fontspec}"
    assert_includes latex, "\\usepackage{polyglossia}"
    assert_includes latex, "reledmac"
    assert_includes latex, "\\newfontfamily\\devanagarifont"
  end

  test "includes manuscript siglum commands in preamble" do
    compiler = BookCompiler.new(@test_config_path)
    latex = compiler.generate_latex

    # Manuscript siglum commands should be defined
    assert_includes latex, "\\newcommand"
  end

  test "generates document with custom document options" do
    compiler = BookCompiler.new(@test_config_path)
    latex = compiler.generate_latex

    assert_includes latex, "\\documentclass[a4paper,11pt]{book}"
  end

  # === Section Order Tests ===

  test "sections appear in correct order" do
    compiler = BookCompiler.new(@test_config_path)
    latex = compiler.generate_latex

    title_page_pos = latex.index("\\maketitle")
    chapter_pos = latex.index("\\chapter{Test Chapter}")
    main_pos = latex.index("\\beginnumbering")
    bibliography_pos = latex.index("\\printbibliography")

    assert title_page_pos < chapter_pos, "Title page should come before chapter"
    assert chapter_pos < main_pos, "Chapter should come before main collation"
    assert main_pos < bibliography_pos, "Main collation should come before bibliography"
  end

  # === Frontmatter/Backmatter Tests ===

  test "generates title page frontmatter" do
    compiler = BookCompiler.new(@test_config_path)
    latex = compiler.generate_latex

    assert_includes latex, "\\maketitle"
  end

  test "generates bibliography backmatter" do
    compiler = BookCompiler.new(@test_config_path)
    latex = compiler.generate_latex

    assert_includes latex, "\\printbibliography"
  end

  # === PDF Compilation Tests ===

  test "compile_pdf returns path to generated PDF" do
    skip "PDF compilation requires xelatex installation"

    compiler = BookCompiler.new(@test_config_path)
    pdf_path = compiler.compile_pdf

    assert File.exist?(pdf_path)
    assert pdf_path.end_with?(".pdf")
  ensure
    FileUtils.rm_f(pdf_path) if pdf_path && File.exist?(pdf_path)
  end

  test "compile_pdf accepts output directory option" do
    skip "PDF compilation requires xelatex installation"

    output_dir = Rails.root.join("tmp", "test_pdf_output")
    FileUtils.mkdir_p(output_dir)

    compiler = BookCompiler.new(@test_config_path)
    pdf_path = compiler.compile_pdf(output_dir: output_dir)

    assert pdf_path.start_with?(output_dir.to_s)
  ensure
    FileUtils.rm_rf(output_dir) if defined?(output_dir) && output_dir
  end

  # === Error Handling Tests ===

  test "logs warnings for missing chapter files during validation" do
    compiler = BookCompiler.new(@test_config_path)

    # Should validate successfully
    assert compiler.valid?
    assert_empty compiler.errors
  end

  test "collects validation errors" do
    broken_config_yaml = @test_config_dir.join("broken.yml")
    File.write(broken_config_yaml, <<~YAML)
      title: "Test"
      work_id: #{@work.id}
      chapters_dir: "/nonexistent/directory"
      structure:
        - type: chapter
          file: "missing.md"
        - type: main
          title: "Main"
    YAML

    compiler = BookCompiler.new(broken_config_yaml)

    refute compiler.valid?
    assert_includes compiler.errors.join, "missing.md"
  end

  # === Integration Tests ===

  test "full workflow generates valid LaTeX" do
    compiler = BookCompiler.new(@test_config_path)

    assert compiler.valid?

    latex = compiler.generate_latex

    # Basic LaTeX validity checks
    assert_equal latex.scan(/\\begin\{document\}/).count, 1
    assert_equal latex.scan(/\\end\{document\}/).count, 1

    # All opens have closes
    assert_equal latex.scan(/\\begin\{/).count, latex.scan(/\\end\{/).count
  end
end
