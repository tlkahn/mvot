require "test_helper"

class ManuscriptsControllerTest < ActionDispatch::IntegrationTest
  test "readings of lines without a locus come last" do
    manuscript = works(:two).manuscripts.create!(title: "New")
    [ nil, "MVT 1.2", "MVT 1.1" ].each do |locus|
      line = works(:two).lines.create!(raw_line: "क", locus: locus)
      Reading.create!(manuscript: manuscript, line: line, lemma_text: "a", reading_text: "to #{locus || "nowhere"}")
    end

    get readings_manuscript_path(manuscript)

    assert_equal [ "to MVT 1.1", "to MVT 1.2", "to nowhere" ], response.body.scan(/to (?:MVT 1.\d|nowhere)/).uniq
  end

  test "manuscripts are listed by title, and a diacritic does not change the place" do
    titles = [ "Nepal", "Śāradā codex", "sharada", "Trivandrum" ]
    titles.reverse_each { |title| works(:two).manuscripts.create!(title: title) }

    get work_manuscripts_path(works(:two))

    assert_equal titles, response.body.scan(Regexp.union(titles)).uniq
  end

  test "the list has the manuscripts of the work only, and a link to add one" do
    work = works(:one)
    works(:two).manuscripts.create!(title: "Of another work")
    get work_manuscripts_path(work)

    assert_select "h1", text: "Manuscripts of #{work.name}"
    assert_select "a[title='New Manuscript'][href=?]", new_work_manuscript_path(work)
    assert_equal work.manuscripts.pluck(:title).sort, css_select(".manuscript-title").map { |title| title.text.strip }.sort
    assert_select ".identifier-tag", text: "accession: 807"
    get work_manuscripts_path(work, format: :json)
    assert_equal work.manuscripts.ids.sort, response.parsed_body.pluck("id").sort
  end
end
