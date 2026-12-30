require "test_helper"
require "support/sharada_witness"
require Rails.root.join("lib/scripts/manuscript_lines_import")

class ManuscriptLinesImportTest < ActiveSupport::TestCase
  include WitnessData

  setup do
    @root = Pathname(Dir.mktmpdir("sharada"))
    @images = @root.join("next to the data/manuscripts")
    ManuscriptPage.stubs(:image_dir).returns(@images)
    DatabaseBackup.stubs(:create)
    @a9 = manuscript("A9")
    VERSES.each_key { |locus| verse(locus) }
    setup_witness
  end

  teardown { @root.rmtree }

  # === What is imported ===

  test "without APPLY it only shows what would change" do
    assert_match(/Nothing saved. Run again with APPLY=yes/, import(apply: false))

    assert_equal 0, ManuscriptPage.count
    assert_not @images.exist?
  end

  test "it saves the pages, their lines and the verses in them" do
    import

    page = @a9.pages.first
    assert_equal [ 1, 600, 400, 0, nil ], [ page.number, page.width, page.height, page.rotation, page.duplicate_of ]
    assert_equal %w[p001.l01 p001.l02 p001.l03], page.lines.map(&:key)
    line = page.lines.second
    assert_equal [ [ 100, 100 ], [ 500, 100 ], [ 500, 140 ], [ 100, 140 ] ], line.outline
    assert_equal [ "kimrupam kim va", nil, false ], [ line.machine_reading, line.editor_reading, line.checked ]
    assert_equal [ "VBT 1.2", "VBT 1.3" ], line.verses.map(&:locus).sort
    assert_empty page.lines.third.verses
    assert_equal %w[p001.l02 p002.l01], keys("VBT 1.3")
  end

  test "it copies the page images next to the data" do
    import

    assert_equal [ "page 1", "page 2" ], @a9.pages.map { |page| @images.join(page.image).read }
    assert_equal "#{Digest::SHA256.hexdigest("page 1")}.jpg", @a9.pages.first.image
    assert_equal 2, @images.children.size
  end

  test "it says how much there is" do
    @witness.correct("p001.l03", "śrī", checked: true)

    assert_match(/^A9: 2 pages, 4 lines, 3 with a verse, 1 checked$/, import(apply: false))
  end

  test "it makes a backup first" do
    DatabaseBackup.expects(:create).once.with { ManuscriptPage.none? }

    import
  end

  test "a second import changes nothing" do
    import
    DatabaseBackup.expects(:create).never

    assert_no_changes -> { state } do
      assert_match(/Nothing to do/, import)
    end
  end

  # === Which verse ===

  # sharada-htr calls the second line without a number after VBT 1.2 "VBT 1.2+2"
  test "a line without a number in the base text is found by its order and its text" do
    first, second = speaker("1.2", 0.2, "Śrī bhairava uvāca"), speaker("1.2", 0.4, "sādhu sādhu", locus: "VBT 1.3ab")
    same = speaker("1.3", 0.2, "śrībhairava uvāca")
    base = VERSES.to_a.insert(2, [ "VBT 1.3+1", "śrībhairava uvāca ." ]).insert(1, [ "VBT 1.2+1", "śrībhairava uvāca ." ], [ "VBT 1.2+2", "sādhu sādhu /" ]).to_h
    witness({ 1 => [ [ "śrībhai", { "VBT 1.2+1" => 0, "VBT 1.2+2" => 0 } ], [ "śrībhai", { "VBT 1.3+1" => 0 } ] ] }, base: base)
    import

    assert_equal [ %w[p001.l01], %w[p001.l01], %w[p001.l02] ], [ first, second, same ].map { |line| line.manuscript_lines.map(&:key) }
  end

  test "it stops if no line of mvot has the text of a line without a number" do
    speaker("1.2", 0.2, "devy uvāca")
    witness({ 1 => [ [ "śrībhai", { "VBT 1.2+1" => 0 } ] ] }, base: VERSES.to_a.insert(1, [ "VBT 1.2+1", "śrībhairava uvāca ." ]).to_h)

    assert_refused(/VBT 1\.2\+1/)
  end

  test "it stops if mvot does not have a verse" do
    vijnanabhairava.lines.find_by!(locus: "VBT 1.3").destroy!

    assert_refused(/VBT 1\.3/)
  end

  test "it stops if mvot has a verse twice" do
    verse("VBT 1.3")

    assert_refused(/VBT 1\.3.*more than once/)
  end

  test "it names the verses whose text is not the same in mvot, and goes on" do
    changed = vijnanabhairava.lines.find_by!(locus: "VBT 1.3")
    changed.update_columns(iast: changed.iast.sub("bhairave", "bhairavi"))
    spaced = vijnanabhairava.lines.find_by!(locus: "VBT 1.2")
    spaced.update_columns(iast: spaced.iast.sub("kiṃrūpaṃ", "kiṃ rūpaṃ"))
    output = import

    assert_match(/NOTE.*VBT 1\.3\b/, output)
    assert_no_match(/VBT 1\.2\b/, output)
    assert_equal %w[p001.l02 p002.l01], keys("VBT 1.3")
  end

  # The page that holds the start of the verse was scanned after the page that holds the rest.
  test "the lines of a verse are in the order of the text if the pages are not" do
    witness({ 4 => [ [ "c", { "VBT 1.2" => 50 } ], [ "d", { "VBT 1.2" => 70 } ] ], 5 => [ [ "a", { "VBT 1.2" => 0 } ], [ "b", { "VBT 1.2" => 20 } ] ] })
    import

    assert_equal %w[p005.l01 p005.l02 p004.l01 p004.l02], keys("VBT 1.2")
  end

  test "a verse that is written twice is in the order of the pages" do
    witness({ 4 => [ [ "a", { "VBT 1.2" => 0 } ] ], 5 => [ [ "b", { "VBT 1.2" => 50 } ], [ "a", { "VBT 1.2" => 0 } ], [ "b", { "VBT 1.2" => 50 } ] ] })
    import

    assert_equal %w[p004.l01 p005.l01 p005.l02 p005.l03], keys("VBT 1.2")
  end

  # === Records that do not fit ===

  test "it stops if the directory is not a witness that the catalog connects to a manuscript of mvot" do
    @witness.manuscript_id = nil
    assert_refused(/A9 has no mvot_manuscript_id/)

    @witness.manuscript_id = Manuscript.maximum(:id) + 1
    assert_refused(/no manuscript #{@witness.manuscript_id}/)

    @witness.manuscript_id = manuscript("B28").id
    assert_refused(/is B28.*not A9/)
  end

  test "it stops if a file is missing or cannot be read" do
    @witness.save.file("lines.jsonl", "{\n")
    assert_refused(/lines.jsonl: line 1/, save: false)

    @witness.save.directory.join("align.jsonl").delete
    assert_refused(/align.jsonl/, save: false)

    @root.join("witnesses/catalog.toml").delete
    assert_refused(/catalog.toml/, save: false)
  end

  test "it stops if a page image is missing or not the one in the records" do
    @witness.save.file("pages/002.jpg", "another scan")
    assert_refused(/page 2: .*002.jpg/, save: false)

    @witness.directory.join("pages/002.jpg").delete
    assert_refused(/page 2: .*002.jpg/, save: false)
  end

  test "it stops if a page image is of a kind that mvot does not show" do
    @witness.pages.last[:file] = "pages/002.tif"
    @witness.file("pages/002.tif", "page 2")

    assert_refused(/page 2: .*002.tif.*jpg or .png/)
  end

  test "it stops if a page was extracted again after its lines were found" do
    @witness.file("pages/002.jpg", "a better scan")
    @witness.pages.last[:sha256] = Digest::SHA256.hexdigest("a better scan")

    assert_refused(/p002.l01: .*sharada segment/)
  end

  test "it stops if a line is on a page that is not there" do
    @witness.lines.last[:page] = 7

    assert_refused(/p002.l01: .*page/)
  end

  test "it stops if a line, page or reading is given twice" do
    { lines: "p002.l01", cold: "p002.l01", align: "p002.l01", pages: "2" }.each do |records, name|
      @witness.public_send(records) << @witness.public_send(records).last
      assert_refused(/#{records}.jsonl: #{name} is given twice/)
      @witness.public_send(records).pop
    end
  end

  test "it stops if the machine readings are of other crops" do
    @witness.segment_again(2)
    @witness.row(@witness.cold, "p002.l01")[:crop_sha256] = "0" * 64

    assert_refused(/p002.l01: .*sharada read/)
  end

  test "it stops if the verses were found for other readings, pages or another base text" do
    @witness.align.last[:reading] = "something else"
    assert_refused(/p002.l01: .*sharada align/)

    @witness.align.pop
    assert_refused(/p002.l01: .*sharada align/)

    @witness = nil
    setup_witness.base["VBT 1.2"] += "x"
    @witness.align.each { |row| row[:base_sha256] = "0" * 64 }
    assert_refused(/base text.*sharada align/)
  end

  test "it stops if an outline is not a list of points" do
    [ [], [ [ 1, 2 ], [ 3, 4 ] ], [ [ 1, 2 ], [ 3, 4 ], [ 5, "<b>" ] ], nil ].each do |outline|
      @witness.lines.last[:polygon] = outline
      assert_refused(/p002.l01: .*outline/)
    end
  end

  # === What changes later ===

  test "the lines of a page that was segmented again are replaced, and only those" do
    import
    kept = @a9.pages.first.lines.ids
    @witness.segment_again(2)
    output = import

    assert_match(/PAGE +2\b/, output)
    assert_no_match(/PAGE +1\b/, output)
    assert_equal kept, @a9.pages.reload.first.lines.ids
    assert_equal [ 105, 50 ], @a9.pages.second.lines.sole.outline.first
    assert_equal %w[p001.l02 p002.l01], keys("VBT 1.3")
  end

  test "a page that is gone from the records is deleted" do
    import
    [ @witness.pages, @witness.lines, @witness.cold, @witness.align ].each { |records| records.reject! { |row| row[:page] == 2 } }

    assert_match(/PAGE +2: deleted/, import)
    assert_equal [ 1 ], @a9.pages.reload.map(&:number)
    assert_equal %w[p001.l02], keys("VBT 1.3")
  end

  test "an image that is missing or damaged is copied again" do
    import
    first, second = @a9.pages.map { |page| @images.join(page.image) }
    first.delete
    second.write("page")
    import

    assert_equal [ "page 1", "page 2" ], [ first, second ].map(&:read)
    assert_equal 2, @images.children.size
  end

  test "a page that repeats another scan has no lines" do
    @witness.add_page(3, [], duplicate_of: 1)
    # What was read before the catalog said so
    @witness.cold << { id: "p003.l01", page: 3, crop_sha256: "0" * 64, reading: "adyapi na" }
    import

    assert_equal [ 1, [] ], [ @a9.pages.last.duplicate_of, @a9.pages.last.lines.to_a ]
  end

  test "it saves how a page has to be turned" do
    @witness.add_page(3, [ [ "adyapi", { "VBT 1.2" => 0 } ] ], rotation: 180)
    import

    assert_equal [ 0, 0, 180 ], @a9.pages.map(&:rotation)
  end

  # === The editor's readings ===

  test "it saves what the editor changed or checked, and nothing else" do
    @witness.correct("p001.l01", "adyāpi na")
    @witness.correct("p001.l03", "śrī", checked: true)
    import

    assert_equal [ [ "adyāpi na", false ], [ nil, false ], [ "śrī", true ] ], @a9.pages.first.lines.map { |line| [ line.editor_reading, line.checked ] }
    assert_equal "adyapi na", @a9.pages.first.lines.first.machine_reading
    assert_equal 0, @a9.readings.count
  end

  test "a transcript that the editor did not touch is not a reading" do
    @witness.transcript = @witness.draft
    import

    assert_empty ManuscriptLine.where.not(editor_reading: nil)
  end

  test "a page marked as done checks its lines" do
    @witness.lines.first(3).each { |line| @witness.correct(line[:id], @witness.row(@witness.cold, line[:id])[:reading], checked: true) }
    @witness.transcript = @witness.draft.sub("p001\n", "p001\tdone\n")
    import

    assert_equal [ true, true, true, false ], @a9.pages.flat_map { |page| page.lines.map(&:checked) }
  end

  test "what the editor did for an old crop does not count, and it says so" do
    @witness.correct("p002.l01", "triśiro", checked: true)
    @witness.segment_again(2)

    assert_match(/NOTE.*p002.l01/, import)
    assert_equal [ nil, false ], @a9.pages.last.lines.sole.then { |line| [ line.editor_reading, line.checked ] }
  end

  test "it stops if the transcript changed after sharada diff" do
    @witness.correct("p002.l01", "triśiro")
    @witness.transcript = @witness.transcript.sub("triśiro", "triśiro\t✓")
    assert_refused(/p002.l01: .*sharada diff/)

    @witness.corrections.clear
    assert_refused(/p002.l01: .*sharada diff/)
  end

  private

  def setup_witness
    witness({
      1 => [ [ "adyapi na", { "VBT 1.2" => 0 } ], [ "kimrupam kim va", { "VBT 1.2" => 40, "VBT 1.3" => 0 } ], [ "śrī", {} ] ],
      2 => [ [ "trisiro", { "VBT 1.3" => 30 } ] ]
    })
  end

  def witness(pages, base: VERSES) = @witness = SharadaWitness.new(@root, manuscript: @a9, base: base.dup, pages: pages)

  # A line between two verses. mvot often has no locus for it.
  def speaker(after, part, iast, locus: nil)
    verse(locus, iast, position: vijnanabhairava.lines.find_by!(locus: "VBT #{after}").id + part)
  end

  # Nothing is saved, and the message says why
  def assert_refused(why, save: true)
    output = nil
    assert_no_changes(-> { state }) { output = import(ok: false, save: save) }
    assert_match(/^STOP.*#{why}/, output)
    assert_match(/Nothing saved/, output)
  end

  # Runs the import and returns what it prints
  def import(apply: true, ok: true, save: true)
    @witness.save if save
    output, = capture_io { assert_equal ok, ManuscriptLinesImport.new(@witness.directory).run(apply: apply) }
    output
  end

  def keys(locus) = vijnanabhairava.lines.find_by!(locus: locus).manuscript_lines.map(&:key)
  def state = [ ManuscriptPage, ManuscriptLine, ManuscriptLinePlace ].map { |model| model.order(:id).map(&:attributes) }
end
