require "test_helper"

class MarkdownImporterTest < ActiveSupport::TestCase
  # Disable fixtures for this test since it's a pure service test
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  # Stub transliteration service for testing parsing without external dependencies
  class StubTransliterationService
    def healthy?
      false # Return false so importer doesn't try to use it
    end
  end

  def setup
    @stub_transliteration_service = StubTransliterationService.new
  end

  # Basic parsing tests

  test "parses simple markdown with H1 header and paragraphs" do
    markdown = <<~MD
      # Bhagavad Gita

      अर्जुन उवाच // 1.1

      धृतराष्ट्र उवाच // 1.2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 2, items.length
    assert_equal "Bhagavad Gita", items[0][:work_name]
    assert_equal "अर्जुन उवाच", items[0][:text]
    assert_equal "1.1", items[0][:locus]
    assert_equal "1.2", items[1][:locus]
  end

  test "parses markdown with H3 headers containing work and section" do
    markdown = <<~MD
      # Bhagavad Gita

      ### Chapter 1

      अर्जुन उवाच // 1.1

      धृतराष्ट्र उवाच // 1.2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 2, items.length
    assert_equal "Bhagavad Gita", items[0][:work_name]
    assert_equal "Chapter 1", items[0][:section_title]
    assert_equal "अर्जुन उवाच", items[0][:text]
  end

  test "parses paragraphs without locus" do
    markdown = <<~MD
      # Test Work

      First verse without locus

      Second verse without locus
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 2, items.length
    assert_equal "First verse without locus", items[0][:text]
    assert_nil items[0][:locus]
    assert_equal "Second verse without locus", items[1][:text]
    assert_nil items[1][:locus]
  end

  test "parses paragraphs with locus using double slash separator" do
    markdown = <<~MD
      # Test Work

      Some Sanskrit text // 1.23.45
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "Some Sanskrit text", items[0][:text]
    assert_equal "1.23.45", items[0][:locus]
  end

  test "ignores H2 headers" do
    markdown = <<~MD
      # Test Work

      ## This is ignored

      First verse // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "First verse", items[0][:text]
  end

  test "skips paragraphs before any work header" do
    markdown = <<~MD
      This should be ignored

      # Test Work

      This should be included // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "This should be included", items[0][:text]
  end

  test "handles multiple works in same document" do
    markdown = <<~MD
      # Work One

      Verse one // 1.1

      # Work Two

      Verse two // 2.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 2, items.length
    assert_equal "Work One", items[0][:work_name]
    assert_equal "Work Two", items[1][:work_name]
  end

  test "handles multiple sections within same work" do
    markdown = <<~MD
      # Main Work

      Verse without section // 1.1

      ### Main Work, Section A

      Verse in section A // 2.1

      ### Main Work, Section B

      Verse in section B // 3.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 3, items.length
    assert_nil items[0][:section_title]
    assert_equal "Main Work, Section A", items[1][:section_title]
    assert_equal "Main Work, Section B", items[2][:section_title]
  end

  test "tracks block_id for each section" do
    markdown = <<~MD
      # Work One

      Verse 1 // 1.1

      ### Work One, Section A

      Verse 2 // 2.1

      # Work Two

      Verse 3 // 3.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items[0][:block_id]
    assert_equal 2, items[1][:block_id]
    assert_equal 3, items[2][:block_id]
  end

  # Edge cases

  test "handles empty markdown" do
    importer = MarkdownImporter.new("", transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 0, items.length
  end

  test "handles markdown with only headers" do
    markdown = <<~MD
      # Work One
      ### Work Two, Section
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 0, items.length
  end

  test "skips YAML frontmatter markers" do
    markdown = <<~MD
      ---
      title: My Work
      ---

      # Test Work

      Verse // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "Verse", items[0][:text]
  end

  test "strips whitespace from headers and text" do
    markdown = <<~MD
      #   Work With Spaces

      Verse with spaces    //   1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal "Work With Spaces", items[0][:work_name]
    assert_equal "Verse with spaces", items[0][:text]
    assert_equal "1.1", items[0][:locus]
  end

  # extract_text helper tests

  test "extract_text handles inline code" do
    markdown = <<~MD
      # Test Work

      Text with `inline code` here // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_includes items[0][:text], "inline code"
  end

  test "extract_text handles line breaks" do
    markdown = <<~MD
      # Test Work

      Line one
      Line two
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    # Paragraphs should be separate items, not concatenated
    # This tests that line breaks within a paragraph are handled
    assert items.length >= 1
  end

  # Integration tests with dry_run

  test "dry_run returns preview without database changes" do
    markdown = <<~MD
      # Test Work

      Verse one // 1.1

      Verse two // 1.2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)

    initial_work_count = Work.count
    initial_line_count = Line.count

    result = importer.run(dry_run: true)

    assert_equal initial_work_count, Work.count
    assert_equal initial_line_count, Line.count
    assert_equal 2, result[:total_lines]
    assert_equal 1, result[:works_count]
    assert result[:preview].is_a?(Array)
  end

  test "logs info and warnings" do
    markdown = <<~MD
      # Test Work

      Verse // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    result = importer.run(dry_run: true)

    assert result[:logs].is_a?(Array)
    assert result[:logs].any? { |log| log[:level] == :info }
  end

  test "returns empty result for markdown with no items" do
    markdown = "# Just a header"

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    result = importer.run(dry_run: true)

    assert_equal 0, result[:total_lines]
    assert_equal 0, result[:works_count]
  end

  # Anchor attachment tests

  test "attach_anchors assigns prev and next locus for gap items" do
    markdown = <<~MD
      # Test Work

      Verse with locus // 1.1

      Gap verse without locus

      Another gap verse

      Verse with locus // 1.4
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)
    importer.send(:attach_anchors!, items)

    assert_nil items[0][:anchor] # Has locus, no anchor
    assert_equal "1.1", items[1][:anchor][:prev]
    assert_equal "1.4", items[1][:anchor][:next]
    assert_equal 1, items[1][:anchor][:gap_index]
    assert_equal 2, items[1][:anchor][:gap_count]
  end

  test "attach_anchors handles trailing gap items" do
    markdown = <<~MD
      # Test Work

      Verse with locus // 1.1

      Gap verse without locus
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)
    importer.send(:attach_anchors!, items)

    assert_equal "1.1", items[1][:anchor][:prev]
    assert_nil items[1][:anchor][:next]
  end

  test "attach_anchors handles leading gap items" do
    markdown = <<~MD
      # Test Work

      Gap verse without locus

      Verse with locus // 1.2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)
    importer.send(:attach_anchors!, items)

    assert_nil items[0][:anchor][:prev]
    assert_equal "1.2", items[0][:anchor][:next]
  end

  # Complex markdown features

  test "handles markdown with emphasis" do
    markdown = <<~MD
      # Test Work

      This *emphasized* text should work // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    # The extract_text method should handle emphasis nodes
    assert_equal 1, items.length
    assert_includes items[0][:text], "emphasized"
  end

  test "handles markdown with strong emphasis" do
    markdown = <<~MD
      # Test Work

      This **bold** text should work // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_includes items[0][:text], "bold"
  end

  # Commentary locus tests

  test "parses root text locus without commentary index" do
    markdown = <<~MD
      # Spandakārikā

      yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau // VSpk 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "VSpk 1.1", items[0][:locus]
    assert_equal "yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau", items[0][:text]
  end

  test "parses commentary locus with nested index" do
    markdown = <<~MD
      # Spandakārikā Commentary

      śam upaśāntāśeṣopatāpaparamānandādvayamaya... // VSpkC 1.1:1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "VSpkC 1.1:1", items[0][:locus]
  end

  test "parses mixed root text and commentary in same document" do
    markdown = <<~MD
      # Spandakārikā with Commentary

      ### Prathamo niḥṣyandaḥ

      yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau // VSpk 1.1

      śam upaśāntāśeṣopatāpaparamānandādvayamaya... // VSpkC 1.1:1

      bahuvacanam anugrahadṛṣṭikaṭākṣitāśeṣānugrāhyābhedaprathanāya // VSpkC 1.1:2

      na kevalaṃ sakalajagatsargasthitisaṃhārakārī... // VSpk 1.2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 4, items.length
    assert_equal "VSpk 1.1", items[0][:locus]
    assert_equal "VSpkC 1.1:1", items[1][:locus]
    assert_equal "VSpkC 1.1:2", items[2][:locus]
    assert_equal "VSpk 1.2", items[3][:locus]
  end

  test "parses commentary with multi-digit indices" do
    markdown = <<~MD
      # Test Commentary

      Commentary line 15 // VSpkC 1.1:15

      Commentary line 100 // VSpkC 1.1:100
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 2, items.length
    assert_equal "VSpkC 1.1:15", items[0][:locus]
    assert_equal "VSpkC 1.1:100", items[1][:locus]
  end

  test "parses different work abbreviations with commentary" do
    markdown = <<~MD
      # Abhinavagupta's Commentary

      Root text // AbhTs 5.2

      Commentary line 1 // AbhTsC 5.2:1

      Commentary line 2 // AbhTsC 5.2:2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 3, items.length
    assert_equal "AbhTs 5.2", items[0][:locus]
    assert_equal "AbhTsC 5.2:1", items[1][:locus]
    assert_equal "AbhTsC 5.2:2", items[2][:locus]
  end

  test "logs commentary info when importing commentary locus" do
    markdown = <<~MD
      # Test Work

      Commentary text // VSpkC 1.1:1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    result = importer.run(dry_run: true)

    # Should have logged info about the commentary
    commentary_log = result[:logs].find { |log| log[:message].include?("Found commentary") }
    assert_not_nil commentary_log, "Expected to find commentary log message"
    assert_includes commentary_log[:message], "VSpkC 1.1:1"
  end

  # Multi-line verse concatenation tests

  test "concatenates two-line verse into single line" do
    markdown = <<~MD
      # Test Work

      yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau /
      taṃ śakticakravibhavaprabhavaṃ śaṃkaraṃ stumaḥ // VSpk 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau / taṃ śakticakravibhavaprabhavaṃ śaṃkaraṃ stumaḥ", items[0][:text]
    assert_equal "VSpk 1.1", items[0][:locus]
  end

  test "concatenates three-line verse into single line" do
    markdown = <<~MD
      # Test Work

      yathoktaṃ rahasyagurubhiḥ /
      nijanijeṣu padeṣu patantv imāḥ karaṇavṛttaya ullasitā mama /
      kṣaṇam apīśa manāgapi maiva bhūt tvadvibhedarasakṣatisāhasam // VSpkC 1.6-7:11
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "yathoktaṃ rahasyagurubhiḥ / nijanijeṣu padeṣu patantv imāḥ karaṇavṛttaya ullasitā mama / kṣaṇam apīśa manāgapi maiva bhūt tvadvibhedarasakṣatisāhasam", items[0][:text]
    assert_equal "VSpkC 1.6-7:11", items[0][:locus]
  end

  test "concatenates multiple multi-line verses correctly" do
    markdown = <<~MD
      # Test Work

      Line one first part /
      Line one second part // 1.1

      Line two first part /
      Line two second part // 1.2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 2, items.length
    # Lines ending with / use space separator, not " / "
    assert_equal "Line one first part / Line one second part", items[0][:text]
    assert_equal "1.1", items[0][:locus]
    assert_equal "Line two first part / Line two second part", items[1][:text]
    assert_equal "1.2", items[1][:locus]
  end

  test "handles single-line verses without concatenation" do
    markdown = <<~MD
      # Test Work

      Single line verse // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "Single line verse", items[0][:text]
    assert_equal "1.1", items[0][:locus]
  end

  test "concatenation preserves section headers and structure" do
    markdown = <<~MD
      # Test Work

      ### Section One

      Multi-line /
      verse here // 1.1

      ### Section Two

      Another /
      multi-line verse // 2.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 2, items.length
    assert_equal "Section One", items[0][:section_title]
    assert_equal "Multi-line / verse here", items[0][:text]
    assert_equal "Section Two", items[1][:section_title]
    assert_equal "Another / multi-line verse", items[1][:text]
  end

  test "concatenation handles verses without locus markers" do
    markdown = <<~MD
      # Test Work

      First line
      Second line

      Third line // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    # First two lines should be concatenated as they're together with / separator
    # Third line should be separate with its locus
    assert_equal 2, items.length
    assert_equal "First line / Second line", items[0][:text]
    assert_nil items[0][:locus]
    assert_equal "Third line", items[1][:text]
    assert_equal "1.1", items[1][:locus]
  end

  test "handles H1, H2, and H3 header hierarchy" do
    markdown = <<~MD
      # Vasugupta: Spandakārikā with the commentary by Kṣemarāja
      ## Text
      ### Spandakārikā, prathamo niḥṣyandaḥ

      yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau /
      taṃ śakticakravibhavaprabhavaṃ śaṃkaraṃ stumaḥ // VSpk 1.1

      śam upaśāntāśeṣopatāpaparamānandādvayamayasvacaitanyasphārapratyabhijñāpanasvarūpam anugrahaṃ karoti yas tam imaṃ svasvabhāvaṃ śaṃkaraṃ stumas taṃ viśvotkarṣitvena parāmṛśantas tatkḷptakalpitapramātṛpadanimajjanena samāviśāmaḥ tatsamāveśa eva hi jīvanmuktiphala iha prakaraṇa upadeśyaḥ // VSpkC 1.1:1

      bahuvacanam anugrahadṛṣṭikaṭākṣitāśeṣānugrāhyābhedaprathanāya // VSpkC 1.1:2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 3, items.length

    # Root text
    assert_equal "Vasugupta: Spandakārikā with the commentary by Kṣemarāja", items[0][:work_name]
    assert_equal "Spandakārikā, prathamo niḥṣyandaḥ", items[0][:section_title]
    assert_equal "yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau / taṃ śakticakravibhavaprabhavaṃ śaṃkaraṃ stumaḥ", items[0][:text]
    assert_equal "VSpk 1.1", items[0][:locus]

    # Commentary line 1
    assert_equal "Vasugupta: Spandakārikā with the commentary by Kṣemarāja", items[1][:work_name]
    assert_equal "Spandakārikā, prathamo niḥṣyandaḥ", items[1][:section_title]
    assert_equal "śam upaśāntāśeṣopatāpaparamānandādvayamayasvacaitanyasphārapratyabhijñāpanasvarūpam anugrahaṃ karoti yas tam imaṃ svasvabhāvaṃ śaṃkaraṃ stumas taṃ viśvotkarṣitvena parāmṛśantas tatkḷptakalpitapramātṛpadanimajjanena samāviśāmaḥ tatsamāveśa eva hi jīvanmuktiphala iha prakaraṇa upadeśyaḥ", items[1][:text]
    assert_equal "VSpkC 1.1:1", items[1][:locus]

    # Commentary line 2
    assert_equal "Vasugupta: Spandakārikā with the commentary by Kṣemarāja", items[2][:work_name]
    assert_equal "Spandakārikā, prathamo niḥṣyandaḥ", items[2][:section_title]
    assert_equal "bahuvacanam anugrahadṛṣṭikaṭākṣitāśeṣānugrāhyābhedaprathanāya", items[2][:text]
    assert_equal "VSpkC 1.1:2", items[2][:locus]
  end

  test "debug concatenation of consecutive single-line verses with locus" do
    markdown = <<~MD
      # Test Work
      ### Section

      First verse // 1.1
      Second verse // 1.2
      Third verse // 1.3
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)

    items = importer.send(:parse_markdown)

    assert_equal 3, items.length
    assert_equal "First verse", items[0][:text]
    assert_equal "1.1", items[0][:locus]
    assert_equal "Second verse", items[1][:text]
    assert_equal "1.2", items[1][:locus]
    assert_equal "Third verse", items[2][:text]
    assert_equal "1.3", items[2][:locus]
  end

  test "handles actual Spandakārikā format with many consecutive commentary lines" do
    markdown = <<~MD
      # Vasugupta: Spandakārikā with the commentary by Kṣemarāja
      ## Text
      ### Spandakārikā, prathamo niḥṣyandaḥ

      yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau /
      taṃ śakticakravibhavaprabhavaṃ śaṃkaraṃ stumaḥ // VSpk 1.1

      śam upaśāntāśeṣopatāpaparamānandādvayamayasvacaitanyasphārapratyabhijñāpanasvarūpam anugrahaṃ karoti yas tam imaṃ svasvabhāvaṃ śaṃkaraṃ stumas taṃ viśvotkarṣitvena parāmṛśantas tatkḷptakalpitapramātṛpadanimajjanena samāviśāmaḥ tatsamāveśa eva hi jīvanmuktiphala iha prakaraṇa upadeśyaḥ // VSpkC 1.1:1
      bahuvacanam anugrahadṛṣṭikaṭākṣitāśeṣānugrāhyābhedaprathanāya // VSpkC 1.1:2
      tam ity anena yad asya asāmānyatvam api dhvanitaṃ tat prathayati yasyety ardhena // VSpkC 1.1:3

      yatra sthitamidaṃ sarvaṃ kāryaṃ yasmāc ca nirgatam /
      tasyānāvṛtarūpatvān na nirodho'sti kutracit // VSpk 1.2
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 5, items.length

    # Root text VSpk 1.1
    assert_equal "Vasugupta: Spandakārikā with the commentary by Kṣemarāja", items[0][:work_name]
    assert_equal "Spandakārikā, prathamo niḥṣyandaḥ", items[0][:section_title]
    assert_equal "yasyonmeṣanimeṣābhyāṃ jagataḥ pralayodayau / taṃ śakticakravibhavaprabhavaṃ śaṃkaraṃ stumaḥ", items[0][:text]
    assert_equal "VSpk 1.1", items[0][:locus]

    # Commentary 1.1:1
    assert_equal "śam upaśāntāśeṣopatāpaparamānandādvayamayasvacaitanyasphārapratyabhijñāpanasvarūpam anugrahaṃ karoti yas tam imaṃ svasvabhāvaṃ śaṃkaraṃ stumas taṃ viśvotkarṣitvena parāmṛśantas tatkḷptakalpitapramātṛpadanimajjanena samāviśāmaḥ tatsamāveśa eva hi jīvanmuktiphala iha prakaraṇa upadeśyaḥ", items[1][:text]
    assert_equal "VSpkC 1.1:1", items[1][:locus]

    # Commentary 1.1:2
    assert_equal "bahuvacanam anugrahadṛṣṭikaṭākṣitāśeṣānugrāhyābhedaprathanāya", items[2][:text]
    assert_equal "VSpkC 1.1:2", items[2][:locus]

    # Commentary 1.1:3
    assert_equal "tam ity anena yad asya asāmānyatvam api dhvanitaṃ tat prathayati yasyety ardhena", items[3][:text]
    assert_equal "VSpkC 1.1:3", items[3][:locus]

    # Root text VSpk 1.2
    assert_includes items[4][:text], "yatra sthitamidaṃ sarvaṃ kāryaṃ"
    assert_includes items[4][:text], "tasyānāvṛtarūpatvān"
    assert_equal "VSpk 1.2", items[4][:locus]
  end

  # LaTeX preservation tests

  test "preserves inline LaTeX with dollar signs" do
    markdown = <<~MD
      # Test Work

      The formula $E = mc^2$ is famous // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_equal "The formula $E = mc^2$ is famous", items[0][:text]
  end

  test "preserves display LaTeX with backslash brackets" do
    markdown = <<~MD
      # Test Work

      The equation \\[x = \\frac{-b \\pm \\sqrt{b^2 - 4ac}}{2a}\\] solves quadratics // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_includes items[0][:text], "\\["
    assert_includes items[0][:text], "\\]"
    assert_includes items[0][:text], "\\frac"
  end

  test "preserves inline LaTeX with backslash parentheses" do
    markdown = <<~MD
      # Test Work

      Inline math \\(a^2 + b^2 = c^2\\) here // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_includes items[0][:text], "\\("
    assert_includes items[0][:text], "\\)"
    assert_includes items[0][:text], "a^2 + b^2 = c^2"
  end

  test "preserves LaTeX commands with backslashes" do
    markdown = <<~MD
      # Test Work

      Use \\textbf{bold} and \\textit{italic} // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_includes items[0][:text], "\\textbf"
    assert_includes items[0][:text], "\\textit"
  end

  test "preserves multiple LaTeX expressions in same line" do
    markdown = <<~MD
      # Test Work

      Both $\\alpha$ and $\\beta$ are Greek letters // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_includes items[0][:text], "$\\alpha$"
    assert_includes items[0][:text], "$\\beta$"
  end

  test "preserves LaTeX in multi-line verses" do
    markdown = <<~MD
      # Test Work

      First line with $x$ /
      Second line with $y$ // 1.1
    MD

    importer = MarkdownImporter.new(markdown, transliteration_service: @stub_transliteration_service)
    items = importer.send(:parse_markdown)

    assert_equal 1, items.length
    assert_includes items[0][:text], "$x$"
    assert_includes items[0][:text], "$y$"
  end

  # Saving to the database

  # Knows each text in three scripts, and can stop working
  class FakeTransliterationService
    TEXTS = [
      { "IAST" => "kiṃ vā", "Devanagari" => "किं वा", "Sharada" => "𑆑𑆴𑆁 𑆮𑆳" },
      { "IAST" => "tathā hi", "Devanagari" => "तथा हि", "Sharada" => "𑆠𑆡𑆳 𑆲𑆴" },
      { "IAST" => "śrīdevy uvāca", "Devanagari" => "श्रीदेव्य् उवाच", "Sharada" => "𑆯𑆫𑆵𑆢𑆼𑆮𑆪 𑆇𑆮𑆳𑆖" }
    ].freeze

    attr_accessor :healthy, :broken

    def initialize = @healthy = true
    def healthy? = healthy

    def detect_script(text) = TEXTS.filter_map { |scripts| scripts.key(text) }.first

    # `broken` is the pair of text and target script that gets this answer, or an error
    def transliterate(text, from:, to:)
      if broken && broken[:text] == text && broken[:to] == to
        raise TransliterationService::TransliterationError, "API returned 500" unless broken.key?(:answer)
        return broken[:answer]
      end

      TEXTS.find { |scripts| scripts[from] == text }.fetch(to)
    end
  end

  def service = @service ||= FakeTransliterationService.new

  def importer(*paragraphs, work: "Probe") = MarkdownImporter.new([ "# #{work}", *paragraphs ].join("\n\n"), transliteration_service: service)

  # Locus, IAST, Devanagari and Sharada of each verse
  def verses(work = "Probe") = Work.find_by!(name: work).lines.order(:id).pluck(:locus, :iast, :raw_line, :sharada)

  test "saves nothing without the transliteration service, and says how to start it" do
    service.healthy = false

    assert_no_difference -> { Work.count + Line.count } do
      error = assert_raises(MarkdownImporter::ImportError) { importer("kiṃ vā // P 1").run }
      assert_match(/\ANothing was imported.*lib\/transliteration_api\/start\.sh/, error.message)
    end
  end

  test "the dry run warns that the transliteration service is missing" do
    service.healthy = false

    result = importer("kiṃ vā // P 1").run(dry_run: true)

    assert_equal [ "The import would stop: #{MarkdownImporter::NO_SERVICE}" ], result[:warnings]
    assert_equal [ "kiṃ vā" ], result[:preview].flat_map { |work| work[:lines].pluck(:text) }
  end

  test "a text in IAST is saved in all scripts, and only once" do
    2.times { importer("kiṃ vā // P 1", "tathā hi // P 2").run }

    assert_equal [ [ "P 1", "kiṃ vā", "किं वा", "𑆑𑆴𑆁 𑆮𑆳" ], [ "P 2", "tathā hi", "तथा हि", "𑆠𑆡𑆳 𑆲𑆴" ] ], verses
  end

  test "a text in Devanagari is saved in all scripts, and only once" do
    2.times { importer("किं वा // P 1", "तथा हि // P 2").run }

    assert_equal [ [ "P 1", "kiṃ vā", "किं वा", "𑆑𑆴𑆁 𑆮𑆳" ], [ "P 2", "tathā hi", "तथा हि", "𑆠𑆡𑆳 𑆲𑆴" ] ], verses
  end

  test "a line without a locus that repeats is saved each time, but not again" do
    text = [ "śrīdevy uvāca", "kiṃ vā // P 1", "śrīdevy uvāca", "tathā hi // P 2" ]
    2.times { importer(*text).run }

    assert_equal [ "śrīdevy uvāca", "kiṃ vā", "śrīdevy uvāca", "tathā hi" ], verses.map(&:second)
  end

  test "the same verse twice in one text is saved once if it has a locus" do
    importer("kiṃ vā // P 1", "kiṃ vā // P 1").run

    assert_equal [ [ "P 1", "kiṃ vā" ] ], verses.map { |verse| verse.first(2) }
  end

  test "a verse that cannot be transliterated stops the import, and nothing is saved" do
    [ { text: "tathā hi", to: "Devanagari" }, { text: "tathā hi", to: "Sharada" }, { text: "tathā hi", to: "Sharada", answer: "" } ].each do |broken|
      service.broken = broken

      assert_no_difference -> { Work.count + Line.count }, broken.inspect do
        error = assert_raises(MarkdownImporter::ImportError, broken.inspect) { importer("kiṃ vā // P 1", "tathā hi // P 2").run }
        assert_match(/\ANothing was imported: P 2 "tathā hi" could not be transliterated/, error.message)
      end
    end
  end

  test "the dry run warns about a verse that cannot be transliterated" do
    service.broken = { text: "tathā hi", to: "Sharada" }

    result = importer("kiṃ vā // P 1", "tathā hi").run(dry_run: true)

    assert_equal [ 'The import would stop: "tathā hi" could not be transliterated (API returned 500)' ], result[:warnings]
    assert_equal [ "kiṃ vā", "tathā hi" ], result[:preview].flat_map { |work| work[:lines].pluck(:text) }
  end

  test "another text for a verse of mvot is left out and named" do
    importer("kiṃ vā // P 1").run
    result = importer("tathā hi // P 1", "śrīdevy uvāca // P 2").run

    assert_equal [ [ "P 1", "kiṃ vā" ], [ "P 2", "śrīdevy uvāca" ] ], verses.map { |verse| verse.first(2) }
    assert_equal [ 'P 1 is in mvot with another text, so this one is left out: "tathā hi"' ], result[:warnings]
    assert_equal 1, result[:total_lines]
  end

  test "a further verse with the same locus is added if the file has the others too" do
    importer("kiṃ vā // P 1").run
    result = importer("kiṃ vā // P 1", "tathā hi // P 1").run

    assert_equal [ [ "P 1", "kiṃ vā" ], [ "P 1", "tathā hi" ] ], verses.map { |verse| verse.first(2) }
    assert_empty result[:warnings]
  end

  test "the dry run says which verses are already in mvot, and saves nothing" do
    importer("śrīdevy uvāca", "kiṃ vā // P 1", "tathā hi // P 2").run

    assert_no_difference -> { Work.count + Line.count } do
      result = importer("śrīdevy uvāca", "किं वा // P 1", "kiṃ vā // P 2", "śrīdevy uvāca", "tathā hi // P 3", "tathā hi // P 3").run(dry_run: true)

      assert_equal [ "in mvot", "in mvot", "other text in mvot", "new", "new", "repeated" ], result[:preview].sole[:lines].pluck(:status)
      assert_equal [ 'P 2 is in mvot with another text, so this one is left out: "kiṃ vā"' ], result[:warnings]
    end
  end

  test "the dry run shows the verses of a new work as new" do
    result = importer("kiṃ vā // P 1", work: "Not There Yet").run(dry_run: true)

    assert_equal [ "new" ], result[:preview].sole[:lines].pluck(:status)
    assert_not Work.exists?(name: "Not There Yet")
  end

  test "a second run starts with no warnings, and says how many verses were already there" do
    import = importer("kiṃ vā // P 1", "tathā hi // P 2")
    service.healthy = false
    assert_equal 1, import.run(dry_run: true)[:warnings].size
    service.healthy = true

    assert_equal({ total_lines: 2, already_there: 0, works_count: 1, warnings: [] }, import.run.except(:logs))
    assert_equal({ total_lines: 0, already_there: 2, works_count: 1, warnings: [] }, import.run.except(:logs))
  end

  test "missing scripts are filled in for verses of the text, and for no others" do
    importer("kiṃ vā // P 1").run
    importer("kiṃ vā // Q 1", work: "Other").run
    Line.where(locus: [ "P 1", "Q 1" ]).update_all(iast: nil, sharada: nil)

    importer("किं वा // P 1").run

    assert_equal [ [ "P 1", "kiṃ vā", "किं वा", "𑆑𑆴𑆁 𑆮𑆳" ] ], verses
    assert_equal [ [ "Q 1", nil, "किं वा", nil ] ], verses("Other")
  end

  test "imports a text only once with the real transliteration service" do
    texts = [ "śrīdevy uvāca", "kiṃ vā navātmabhedena bhairave bhairavākṛtau /\ntriśirobhedabhinnaṃ vā kiṃ vā śaktitrayātmakam // VBT 1.3", "deva // VBT 1.4", "śrīdevy uvāca" ]
    2.times { MarkdownImporter.new("# Probe\n\n#{texts.join("\n\n")}").run }
    in_devanagari = MarkdownImporter.new("# Probe\n\n#{verses.map { |locus, _, devanagari, _| [ devanagari, locus ].compact.join(" // ") }.join("\n\n")}").run

    assert_equal [ nil, "VBT 1.3", "VBT 1.4", nil ], verses.map(&:first)
    assert_equal "किं वा नवात्मभेदेन भैरवे भैरवाकृतौ / त्रिशिरोभेदभिन्नं वा किं वा शक्तित्रयात्मकम्", verses.second.third
    assert verses.flatten.compact.none?(&:blank?) && verses.all? { |verse| verse.last(3).all?(&:present?) }
    assert_equal [ 0, 4 ], in_devanagari.values_at(:total_lines, :already_there)
  end

  test "a line without a locus is new if its text is, whatever else is in mvot" do
    importer("śrīdevy uvāca", "kiṃ vā // P 1").run
    result = importer("tathā hi", "kiṃ vā // P 1").run

    assert_equal [ "śrīdevy uvāca", "kiṃ vā", "tathā hi" ], verses.map(&:second)
    assert_empty result[:warnings]
  end

  test "a second file of a work adds its own lines without a locus" do
    first = [ "śrīdevy uvāca", "kiṃ vā // P 1.1" ]
    second = [ "śrīdevy uvāca", "tathā hi // P 2.1" ]
    2.times { [ first, second ].each { |text| importer(*text).run } }

    assert_equal [ "śrīdevy uvāca", "kiṃ vā", "śrīdevy uvāca", "tathā hi" ], verses.map(&:second)
  end

  test "without loci, the section tells lines with the same text apart" do
    first = [ "### One", "śrīdevy uvāca", "kiṃ vā" ]
    second = [ "### Two", "śrīdevy uvāca" ]
    2.times { [ first, second ].each { |text| importer(*text).run } }

    assert_equal [ "śrīdevy uvāca", "kiṃ vā", "śrīdevy uvāca" ], verses.map(&:second)
  end

  test "a verse added next to a line without a locus does not make that line new" do
    importer("kiṃ vā // P 1", "śrīdevy uvāca", "tathā hi // P 3").run
    importer("kiṃ vā // P 1", "kiṃ vā // P 2", "śrīdevy uvāca", "tathā hi // P 3").run
    importer("kiṃ vā // P 1", "kiṃ vā // P 2", "śrīdevy uvāca", "śrīdevy uvāca // P 2b", "tathā hi // P 3").run

    assert_equal [ "P 1", nil, "P 3", "P 2", "P 2b" ], verses.map(&:first)
  end

  # The verses in the order in which mvot shows them
  def text(work = "Probe") = Work.find_by!(name: work).lines.in_text_order.map { |verse| verse.locus || verse.iast }

  test "verses added in the middle of a text go to their place" do
    importer("kiṃ vā // P 1", "tathā hi // P 4", "kiṃ vā // P 5").run
    importer("kiṃ vā // P 1", "kiṃ vā // P 2", "tathā hi // P 3", "tathā hi // P 4", "kiṃ vā // P 5").run

    assert_equal [ "P 1", "P 2", "P 3", "P 4", "P 5" ], text
  end

  test "verses added before the first one, and next to a corrected one, go to their place" do
    importer("kiṃ vā // P 2", "kiṃ vā // P 3", "kiṃ vā // P 5").run
    Line.where(locus: "P 3").update_all(iast: "kiṃ ca", raw_line: "किं च")
    importer("tathā hi // P 0", "tathā hi // P 1", "kiṃ vā // P 2", "kiṃ vā // P 3", "tathā hi // P 4", "kiṃ vā // P 5").run

    assert_equal [ "P 0", "P 1", "P 2", "P 3", "P 4", "P 5" ], text
  end

  test "a verse added after a corrected one goes there, also if a later file follows" do
    [ "P 1", "P 9" ].each { |locus| importer("kiṃ vā // #{locus}").run }
    Line.where(locus: "P 1").update_all(iast: "kiṃ ca", raw_line: "किं च")
    importer("kiṃ vā // P 1", "tathā hi // P 2").run

    assert_equal [ "P 1", "P 2", "P 9" ], text
  end

  test "speaker lines that an earlier import left out come back at their place" do
    file = [ "śrīdevy uvāca", "kiṃ vā // P 1", "śrīdevy uvāca", "kiṃ vā // P 2", "śrīdevy uvāca", "kiṃ vā // P 3" ]
    importer(*file).run
    Line.where(locus: nil, iast: "śrīdevy uvāca").order(:id).offset(1).to_a.each(&:destroy!)
    2.times { importer(*file).run }

    assert_equal [ "śrīdevy uvāca", "P 1", "śrīdevy uvāca", "P 2", "śrīdevy uvāca", "P 3" ], text
  end

  test "a new text, verses added at its end, and a second file need no position" do
    importer("kiṃ vā // P 1").run
    importer("kiṃ vā // P 1", "tathā hi // P 2").run
    importer("kiṃ vā // P 3").run

    assert_equal [ "P 1", "P 2", "P 3" ], text
    assert_empty Work.find_by!(name: "Probe").lines.where.not(position: nil)
  end

  test "verses added to the same place one after the other keep the order of the file" do
    all = (1..9).map { |number| "kiṃ vā // P #{number}" }
    [ [ 0, 8 ], [ 0, 3, 5, 8 ], [ 0, 1, 3, 4, 5, 7, 8 ], (0..8).to_a ].each { |numbers| importer(*all.values_at(*numbers)).run }

    assert_equal (1..9).map { |number| "P #{number}" }, text
  end

  test "a text that grows before its last verse keeps its order, however often" do
    importer("kiṃ vā // Q 1", work: "Other").run
    file = [ "kiṃ vā // P 1", "tathā hi // P end" ]
    importer(*file).run

    (1..12).each do |chapter|
      file.insert(-2, *(1..10).map { |number| "kiṃ vā // P #{chapter}.#{number}" })
      importer(*file).run
    end

    assert_equal file.map { |verse| verse.split(" // ").last }, text
    assert_nil Line.find_by!(locus: "Q 1").position
  end

  test "a line without a locus stays one line when verses are added on both sides of it" do
    importer("kiṃ vā // P 1", "śrīdevy uvāca", "kiṃ vā // P 4").run
    importer("kiṃ vā // P 1", "tathā hi // P 2", "śrīdevy uvāca", "tathā hi // P 3", "kiṃ vā // P 4").run

    assert_equal [ "P 1", "P 2", "śrīdevy uvāca", "P 3", "P 4" ], text
  end

  test "verses of another section can have the same loci" do
    importer("### One", "kiṃ vā // 1", "tathā hi // 2").run
    result = importer("### Two", "tathā hi // 1", "kiṃ vā // 2").run

    assert_equal [ "1", "2", "1", "2" ], text
    assert_empty result[:warnings]
  end

  test "a corrected verse is not added again if its section is the same, or was not known" do
    importer("### One", "kiṃ vā // 1", "tathā hi // 2").run
    Line.where(locus: "1").update_all(iast: "kiṃ ca", raw_line: "किं च")
    assert_equal 0, importer("### One", "kiṃ vā // 1", "tathā hi // 2").run[:total_lines]

    Line.where(locus: "1").update_all(meta: {})
    assert_equal 0, importer("### One", "kiṃ vā // 1", "tathā hi // 2").run[:total_lines]
  end

  test "a line without a locus stays one line when one of several files grows around it" do
    importer("śrīdevy uvāca", "kiṃ vā // P 2.1").run
    importer("śrīdevy uvāca", "kiṃ vā // P 1.3").run
    importer("śrīdevy uvāca", "kiṃ vā // P 1.2", "kiṃ vā // P 1.3").run

    assert_equal [ "śrīdevy uvāca", "P 2.1", "śrīdevy uvāca", "P 1.2", "P 1.3" ], text
  end

  test "a line without a locus is found between the verses it stands between now, not where it was first" do
    [ [ 1, nil, 9 ], [ 1, 3, nil, 9 ], [ 1, nil, 3, 4, nil, 5, 9 ] ].each do |numbers|
      importer(*numbers.map { |number| number ? "kiṃ vā // P #{number}" : "śrīdevy uvāca" }).run
    end

    assert_equal [ "P 1", "śrīdevy uvāca", "P 3", "P 4", "śrīdevy uvāca", "P 5", "P 9" ], text
  end

  test "a file with a part of the text does not add a line without a locus again" do
    importer("kiṃ vā // P 1", "śrīdevy uvāca", "kiṃ vā // P 2").run

    assert_equal 0, importer("śrīdevy uvāca", "kiṃ vā // P 2").run[:total_lines]
  end

  test "a second file with the same loci in another section keeps its own lines and comes after the first" do
    importer("### One", "śrīdevy uvāca", "kiṃ vā // 1", "tathā hi // 2").run
    importer("### Two", "śrīdevy uvāca", "tathā hi // 1", "kiṃ vā // 2").run

    assert_equal [ "One śrīdevy uvāca", "One kiṃ vā", "One tathā hi", "Two śrīdevy uvāca", "Two tathā hi", "Two kiṃ vā" ],
                 Work.find_by!(name: "Probe").lines.in_text_order.map { |line| "#{line.meta["section"]} #{line.iast}" }
  end

  test "a later file keeps its order when verses are added around its first line" do
    importer("kiṃ vā // P 2.1").run
    importer("śrīdevy uvāca", "kiṃ vā // P 1.3").run
    importer("śrīdevy uvāca", "kiṃ vā // P 1.1", "kiṃ vā // P 1.3").run
    importer("śrīdevy uvāca", "kiṃ vā // P 1.1", "śrīdevy uvāca", "kiṃ vā // P 1.3").run

    assert_equal [ "P 2.1", "śrīdevy uvāca", "P 1.1", "śrīdevy uvāca", "P 1.3" ], text
  end

  # Finding the work

  # Name, slug and text of each work that an import made or found
  def works(*names) = Work.where(name: names).order(:id).map { |work| [ work.name, work.slug, work.lines.in_text_order.pluck(:iast) ] }

  test "names without Latin letters get a work each" do
    importer("kiṃ vā // 1", work: "मालिनी").run

    assert_equal [ "new" ], importer("tathā hi // 1", work: "शिवसूत्र").run(dry_run: true)[:preview].flat_map { |work| work[:lines].pluck(:status) }
    importer("tathā hi // 1", work: "शिवसूत्र").run
    assert_equal [ [ "मालिनी", nil, [ "kiṃ vā" ] ], [ "शिवसूत्र", nil, [ "tathā hi" ] ] ], works("मालिनी", "शिवसूत्र")
    assert_equal 0, importer("tathā hi // 1", work: "शिवसूत्र").run[:total_lines]
  end

  test "a number or a Latin part does not make two names the same" do
    [ [ "मालिनी 1", "शिवसूत्र 1" ], [ "मालिनी (Abhinavagupta)", "शिवसूत्र (Abhinavagupta)" ], [ "Tantrāloka १", "Tantrāloka २" ] ].each do |first, second|
      importer("kiṃ vā // 1", work: first).run
      importer("tathā hi // 1", work: second).run

      assert_equal [ [ first, nil, [ "kiṃ vā" ] ], [ second, nil, [ "tathā hi" ] ] ], works(first, second)
    end
  end

  test "a work whose slug was changed is found by its name" do
    importer("kiṃ vā // 1", work: "Vijñānabhairava").run
    Work.find_by!(name: "Vijñānabhairava").update!(slug: "vbt")

    assert_equal 0, importer("kiṃ vā // 1", work: "Vijñānabhairava").run[:total_lines]
    assert_equal [ [ "Vijñānabhairava", "vbt", [ "kiṃ vā" ] ] ], works("Vijñānabhairava")
  end

  test "a name in other code points is the same name" do
    one_letter, two_letters = "\u0958ālī", "\u0915\u093Cālī"
    importer("kiṃ vā // 1", work: one_letter).run

    assert_equal 0, importer("kiṃ vā // 1", work: two_letters).run[:total_lines]
    assert_equal 0, importer("kiṃ vā // 1", work: one_letter).run[:total_lines]
    assert_equal 1, Work.where(name: [ one_letter, two_letters ]).count
  end

  test "a work is found by its slug when its name was changed, or is written without diacritics" do
    importer("kiṃ vā // 1", work: "Tantrasāra").run
    assert_equal 0, importer("kiṃ vā // 1", work: "Tantrasara").run[:total_lines]

    Work.find_by!(name: "Tantrasāra").update!(name: "Tantrasāra of Abhinavagupta")
    assert_equal 0, importer("kiṃ vā // 1", work: "Tantrasāra").run[:total_lines]
  end

  test "of two works with the same name, the one with the slug of the name is used" do
    Work.create!(name: "Tantrasāra", slug: "older")
    Work.create!(name: "Tantrasāra", slug: "tantrasara")
    importer("kiṃ vā // 1", work: "Tantrasāra").run

    assert_equal [ [ "Tantrasāra", "older", [] ], [ "Tantrasāra", "tantrasara", [ "kiṃ vā" ] ] ], works("Tantrasāra")
  end

  test "the dry run says if the work is new" do
    importer("kiṃ vā // 1", work: "मालिनी").run
    status = ->(name) { importer("kiṃ vā // 1", work: name).run(dry_run: true)[:preview].sole[:status] }
    assert_equal [ "in mvot", "new" ], [ "मालिनी", "मालिनि" ].map(&status)

    Work.find_by!(name: "मालिनी").update!(name: "मालिनीविजय")
    assert_equal "new", status.call("मालिनी")
  end
end
