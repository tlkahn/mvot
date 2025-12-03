require "test_helper"

class BibliographyParserTest < ActiveSupport::TestCase
  def setup
    @bib_content = <<~BIBTEX
      % This is a comment
      @book{smith2020,
        author = {Smith, John},
        title = {Sanskrit Grammar: A Complete Guide},
        year = {2020},
        publisher = {Oxford University Press},
        address = {Oxford}
      }

      @article{jones2019,
        author = "Jones, Mary and Brown, David",
        title = "Morphological Analysis in Classical Sanskrit",
        journal = {Journal of Sanskrit Studies},
        year = 2019,
        volume = {45},
        number = {2},
        pages = {123-145}
      }

      @incollection{taylor2018,
        author = {Taylor, Robert},
        title = {Critical Editions of Sanskrit Texts},
        booktitle = {Handbook of Indology},
        editor = {Williams, Sarah},
        year = {2018},
        publisher = {Brill},
        pages = {200-250}
      }
    BIBTEX

    @temp_file = Tempfile.new([ "test_bibliography", ".bib" ])
    @temp_file.write(@bib_content)
    @temp_file.close
  end

  def teardown
    @temp_file.unlink if @temp_file
  end

  test "initializes with empty entries when no files provided" do
    parser = BibliographyParser.new
    assert_empty parser.entries
    assert_empty parser.all_keys
    assert_not parser.any?
  end

  test "loads and parses a bib file" do
    parser = BibliographyParser.new([ @temp_file.path ])

    assert parser.any?
    assert_equal 3, parser.entries.size
    assert_includes parser.all_keys, "smith2020"
    assert_includes parser.all_keys, "jones2019"
    assert_includes parser.all_keys, "taylor2018"
  end

  test "parses book entry correctly" do
    parser = BibliographyParser.new([ @temp_file.path ])
    entry = parser.lookup("smith2020")

    assert_not_nil entry
    assert_equal "book", entry[:type]
    assert_equal "Smith, John", entry[:author]
    assert_equal "Sanskrit Grammar: A Complete Guide", entry[:title]
    assert_equal "2020", entry[:year]
    assert_equal "Oxford University Press", entry[:publisher]
    assert_equal "Oxford", entry[:address]
  end

  test "parses article entry with quoted values" do
    parser = BibliographyParser.new([ @temp_file.path ])
    entry = parser.lookup("jones2019")

    assert_not_nil entry
    assert_equal "article", entry[:type]
    assert_equal "Jones, Mary and Brown, David", entry[:author]
    assert_equal "Morphological Analysis in Classical Sanskrit", entry[:title]
    assert_equal "Journal of Sanskrit Studies", entry[:journal]
    assert_equal "45", entry[:volume]
    assert_equal "2", entry[:number]
    assert_equal "123-145", entry[:pages]
  end

  test "parses numeric year values" do
    parser = BibliographyParser.new([ @temp_file.path ])
    entry = parser.lookup("jones2019")

    # Numeric values are stored as strings
    assert_equal "2019", entry[:year]
  end

  test "lookup returns nil for non-existent key" do
    parser = BibliographyParser.new([ @temp_file.path ])

    assert_nil parser.lookup("nonexistent")
  end

  test "key_exists? returns correct boolean" do
    parser = BibliographyParser.new([ @temp_file.path ])

    assert parser.key_exists?("smith2020")
    assert_not parser.key_exists?("nonexistent")
  end

  test "ignores comments in bib file" do
    parser = BibliographyParser.new([ @temp_file.path ])

    # Should still parse correctly despite comment at top
    assert_equal 3, parser.entries.size
  end

  test "handles missing file gracefully" do
    parser = BibliographyParser.new([ "/nonexistent/path/file.bib" ])

    assert_empty parser.entries
    assert parser.logs.any? { |log| log[:level] == :warn && log[:message].include?("not found") }
  end

  test "loads multiple bib files" do
    # Create a second temp file
    second_content = <<~BIBTEX
      @book{williams2021,
        author = {Williams, Alice},
        title = {Another Book},
        year = {2021},
        publisher = {Cambridge}
      }
    BIBTEX

    second_file = Tempfile.new([ "test_bibliography2", ".bib" ])
    second_file.write(second_content)
    second_file.close

    parser = BibliographyParser.new([ @temp_file.path, second_file.path ])

    assert_equal 4, parser.entries.size
    assert parser.key_exists?("smith2020")
    assert parser.key_exists?("williams2021")

    second_file.unlink
  end

  test "handles entries with nested braces in values" do
    nested_content = <<~BIBTEX
      @book{nested2020,
        author = {Author, Test},
        title = {A Title with {Special} Characters},
        year = {2020}
      }
    BIBTEX

    temp = Tempfile.new([ "nested", ".bib" ])
    temp.write(nested_content)
    temp.close

    parser = BibliographyParser.new([ temp.path ])
    entry = parser.lookup("nested2020")

    assert_not_nil entry
    assert_equal "A Title with {Special} Characters", entry[:title]

    temp.unlink
  end

  test "load_default loads from lib/bibliography directory" do
    # This test verifies the class method exists and works
    # It may return empty if no files exist in lib/bibliography (files are gitignored)
    parser = BibliographyParser.load_default

    assert_instance_of BibliographyParser, parser
    # The method should work even if no .bib files are present
    # (bibliography files are now gitignored and may not exist in CI)
  end
end
