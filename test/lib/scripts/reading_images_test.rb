require "test_helper"
require Rails.root.join("lib/scripts/reading_images")

class ReadingImagesTest < ActiveSupport::TestCase
  include WitnessData

  LINK = { "url" => "skim:///scans/A page.pdf#page=5&point=100,300", "page" => 4, "point" => [ 100, 300 ] }.freeze

  IMAGE = { "dzi_path" => "scans/a_page_5.dzi", "page_height" => 400, "page_width" => 600, "image_width" => 1200, "image_height" => 800 }.freeze

  setup do
    DatabaseBackup.stubs(:create)
    @images = Pathname(Dir.mktmpdir("tiles"))
    ReadingImages.stubs(:image_dir).returns(@images)
    add_image(IMAGE["dzi_path"])
    Reading.update_all(pdf_link: nil)
    @s999 = manuscript("S999")
    @verse = verse("VBT 1.2")
  end

  teardown { @images.rmtree }

  test "a link that was encoded as JSON again is repaired" do
    damaged = [ 1, 2, 9 ].map { |times| reading(times.times.reduce(LINK) { |link, _| link.to_json }) }
    empty = [ nil, "", {} ].map { |link| reading(link) }

    run_script

    damaged.each { |reading| assert_equal LINK, reading.reload.pdf_link }
    assert_equal [ nil, "", {} ], empty.map { |reading| reading.reload.pdf_link }
  end

  test "a reading gets the image of another reading on the same page, and keeps its own place" do
    reading(LINK.merge(IMAGE))
    place = { "url" => LINK["url"].sub("100,300", "7,8"), "point" => [ 7, 8 ] }
    same = reading(LINK.merge(place))
    damaged = reading(LINK.merge(place).to_json.to_json)
    others = [ { "page" => 5 }, { "url" => LINK["url"].sub("A page", "B page") }, { "url" => nil } ].map { |other| reading(LINK.merge(other)) }

    run_script

    [ same, damaged ].each { |reading| assert_equal LINK.merge(place, IMAGE), reading.reload.pdf_link }
    others.each { |reading| assert_nil reading.reload.pdf_link["dzi_path"] }
  end

  test "the path of a scan can be written with composed or with separate accents" do
    composed, separate = %i[nfc nfd].map { |form| LINK.merge("url" => "skim:///scans/Vijñāna.pdf#page=5".unicode_normalize(form)) }
    reading(composed.merge(IMAGE))
    other = reading(separate)

    run_script

    assert_equal separate.merge(IMAGE), other.reload.pdf_link
  end

  test "readings without an image are listed, with the command that makes it" do
    reading(LINK.merge(IMAGE))
    reading(LINK.merge("page" => 4))
    assert_no_match(/generate_tiles/, run_script)
    assert @result

    2.times { reading(LINK.merge("url" => "skim:///scans/B Vijñā.1.pdf#page=7&point=1,2", "page" => 6)) }
    output = run_script

    assert_not @result
    assert_match(/without an image: 2$/, output)
    assert_match(/S999 +VBT 1.2 +p. 7$/, output)
    assert_equal [ 'bin/rails "manuscripts:generate_tiles[/scans/B Vijñā.1.pdf,7,vbt/b_vij_1_page_7]"' ], output.scan(/bin\/rails.*generate_tiles.*/)
  end

  test "an image without a file is none, and is not given to other readings" do
    lost = IMAGE.merge("dzi_path" => "scans/lost.dzi")
    readings = [ reading(LINK.merge(lost)), reading(LINK) ]

    assert_match(/without an image: 2$/, run_script)
    assert_nil readings.last.reload.pdf_link["dzi_path"]

    reading(LINK.merge(IMAGE))
    run_script

    assert @result
    readings.each { |reading| assert_equal IMAGE["dzi_path"], reading.reload.pdf_link["dzi_path"] }
  end

  test "imported lines are an image" do
    outline(@s999, 5, @verse => [ 0 ])
    reading = reading(LINK.to_json)
    reading(LINK.merge(IMAGE), line: verse("VBT 1.3"))

    run_script

    assert @result
    assert_equal LINK, reading.reload.pdf_link
  end

  test "without APPLY it only shows what would change" do
    DatabaseBackup.expects(:create).never
    given = reading(LINK.merge(IMAGE))
    alone, damaged = reading(LINK), reading(LINK.merge(IMAGE).to_json)

    output = run_script(apply: false)

    assert_match(/IMAGE +#{alone.id} .* p. 5$/, output)
    assert_match(/REPAIR +#{damaged.id} .* p. 5$/, output)
    assert_no_match(/#{given.id} /, output)
    assert_match(/Nothing saved. Run again with APPLY=yes/, output)
    assert_equal [ LINK, LINK.merge(IMAGE).to_json ], [ alone, damaged ].map { |reading| reading.reload.pdf_link }
  end

  test "it makes a backup before it saves, and does not touch the readings that need nothing" do
    given, alone = reading(LINK.merge(IMAGE)), reading(LINK)
    before = given.reload.updated_at
    DatabaseBackup.expects(:create).once.with { alone.reload.pdf_link == LINK }.returns("the backup")

    travel(1.hour) { assert_match(/Backup: the backup.*Saved: 1 reading/m, run_script) }
    travel(1.hour) { assert_match(/Nothing to do/, run_script) }

    assert_equal before, given.reload.updated_at
  end

  test "it saves all changes or none" do
    reading(LINK.merge(IMAGE))
    alone = [ reading(LINK), reading(LINK) ]
    alone.last.update_column(:lemma_text, "")

    assert_raises(ActiveRecord::RecordInvalid) { run_script }
    assert_equal [ LINK, LINK ], alone.map { |reading| reading.reload.pdf_link }
  end

  private

  def add_image(path)
    @images.join(path).dirname.mkpath
    @images.join(path).write("<Image/>")
  end

  def reading(link, line: @verse, manuscript: @s999)
    record(line, manuscript, { "deva" => "devi #{@count = @count.to_i + 1}" }, pdf_link: link).first
  end

  def run_script(apply: true)
    output, = capture_io { @result = ReadingImages.new.run(apply: apply) }
    output
  end
end
