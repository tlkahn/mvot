require "test_helper"

# Where the back button in the header leads if the tab has no previous page, for example in a new tab
class BackFallbackTest < ActionDispatch::IntegrationTest
  include WitnessData

  setup do
    @work = works(:one)
  end

  test "pages without a place of their own lead to their work, or to the works list" do
    { settings_path => [ "Works", root_path ], about_path => [ "Works", root_path ], work_lines_path(@work) => [ "Works", root_path ],
      work_path(@work) => [ @work.name, work_lines_path(@work, chapter: 1) ],
      work_manuscripts_path(@work) => [ @work.name, work_lines_path(@work, chapter: 1) ] }.each do |path, (label, target)|
      get path
      assert_back_to label, target, path
    end

    [ root_path, works_path ].each do |path|
      get path
      assert_select ".back-button[hidden]", { count: 1 }, path
      assert_select ".back-button[data-back-fallback-url-value]", false, path
    end
  end

  test "a verse and its edit form lead to the verse in its chapter, with the chosen witness" do
    line = verse("VBT 1.2")
    record line, manuscript("B28"), { "saṃśayaḥ" => "saṃśayā" }
    chapter = work_lines_path(vijnanabhairava, chapter: 1, anchor: "line-#{line.id}")

    { line_path(line) => chapter, edit_line_path(line) => chapter,
      line_path(line, witness: "B28") => work_lines_path(vijnanabhairava, chapter: 1, witness: "B28", anchor: "line-#{line.id}")
    }.each do |path, target|
      get path
      assert_back_to "Vijñānabhairava", target, path
    end
  end

  test "the readings of a verse lead to the verse in its chapter, with the chosen witness" do
    line = verse("VBT 1.2")
    record line, manuscript("B28"), { "saṃśayaḥ" => "saṃśayā" }

    get line_readings_path(line)
    assert_back_to "Vijñānabhairava", work_lines_path(vijnanabhairava, chapter: 1, anchor: "line-#{line.id}")
    get line_readings_path(line, witness: "B28")
    assert_back_to "Vijñānabhairava", work_lines_path(vijnanabhairava, chapter: 1, witness: "B28", anchor: "line-#{line.id}")
  end

  test "a verse in a manuscript leads to the verse in its chapter" do
    line = verse("VBT 1.2")

    get line_witness_path(line, manuscript("B28"))
    assert_back_to "Vijñānabhairava", work_lines_path(vijnanabhairava, chapter: 1, anchor: "line-#{line.id}")
  end

  test "a reading and its forms lead to the readings of the verse" do
    reading = readings(:one)

    [ reading_path(reading), edit_reading_path(reading), new_line_reading_path(reading.line) ].each do |path|
      get path
      assert_back_to "Readings", line_readings_path(reading.line), path
    end
  end

  test "a manuscript leads to the manuscripts of its work, and its other pages to the manuscript" do
    manuscript = manuscripts(:vijnanabhairava_manuscript)
    list = [ "Manuscripts", work_manuscripts_path(manuscript.work) ]
    itself = [ manuscript.title, manuscript_path(manuscript) ]

    { manuscript_path(manuscript) => list, new_work_manuscript_path(manuscript.work) => list,
      edit_manuscript_path(manuscript) => itself, readings_manuscript_path(manuscript) => itself }.each do |path, (label, target)|
      get path
      assert_back_to label, target, path
    end
  end

  test "a manuscript without a title leads back under 'Manuscript'" do
    manuscript = manuscripts(:vijnanabhairava_manuscript)

    [ "", "  " ].each do |title|
      manuscript.update_column(:title, title)
      [ edit_manuscript_path(manuscript), readings_manuscript_path(manuscript) ].each do |path|
        get path
        assert_back_to "Manuscript", manuscript_path(manuscript), "#{path} with title #{title.inspect}"
      end
    end
  end

  test "a history leads to the verse of the record, and for a reading to the readings of the verse" do
    translation = lines(:two).translations.create!(content: "A translation")

    { line_history_path(lines(:one)) => lines(:one), item_history_path(items(:one)) => lines(:one),
      original_history_path(originals(:two)) => lines(:two), translation_history_path(translation) => lines(:two) }.each do |path, line|
      get path
      assert_back_to line.locus, line_path(line), path
    end

    get reading_history_path(readings(:one))
    assert_back_to "Readings", line_readings_path(readings(:one).line)
  end

  test "a version leads to the list of versions, and a discarded one to the trash" do
    version = versions(:unreviewed_line_update)

    get admin_version_path(version)
    assert_back_to "Versions", admin_versions_path
    get admin_version_path(version, unreviewed: true)
    assert_back_to "Versions", admin_versions_path(unreviewed: true)
    version.discard
    get admin_version_path(version)
    assert_back_to "Trash", trash_admin_versions_path
    get trash_admin_versions_path
    assert_back_to "Versions", admin_versions_path
  end

  test "a translation work and its forms lead to the list of translation works" do
    work = translation_works(:one)

    [ translation_work_path(work), edit_translation_work_path(work), new_translation_work_path ].each do |path|
      get path
      assert_back_to "Translation Works", translation_works_path, path
    end
  end

  test "a verse without a chapter leads to all verses of its work" do
    line = lines(:one)
    assert_nil line.chapter

    get line_path(line)
    assert_back_to @work.name, work_lines_path(@work, anchor: "line-#{line.id}")
  end

  private

  def assert_back_to(label, target, message = nil)
    assert_response :success
    assert_select ".back-button[href=?][data-back-fallback-url-value=?]", target, target, { count: 1 }, message
    assert_select ".back-button [data-back-target=label]", { text: label }, message
  end
end
