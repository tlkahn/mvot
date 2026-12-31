require "test_helper"

class WorksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @work = works(:one)
    @premium_work = works(:premium_work)
    @hidden_work = works(:hidden_work)
  end

  # === Order Tests ===

  test "works are listed by name, and a diacritic does not change the place" do
    Work.update_all(name: "Tantrasāra", category: "Philosophy", subcategory: "b")
    names = %w[Abhinavagupta Īśvarapratyabhijñā kubjikā Śivasūtra Svacchanda]
    names.reverse_each { |name| Work.create!(name: name, slug: name.parameterize, category: "Philosophy", subcategory: "b") }

    [ works_path, edit_all_works_path, new_translation_work_path ].each do |path|
      get path
      assert_equal names, response.body.scan(Regexp.union(names)).uniq, path
    end
  end

  # === Header Tests ===

  test "the header links to the About page, left of the settings" do
    get works_path

    assert_equal [ about_path, settings_path ], css_select(".header-right a").map { |link| link["href"] }.last(2)
  end

  test "About and Settings are icons with a tooltip and a label" do
    get works_path

    { "About" => about_path, "Settings" => settings_path }.each do |name, path|
      assert_select "header a[href='#{path}'][title='#{name}'][aria-label='#{name}']", text: "" do
        assert_select "svg.icon"
      end
    end
  end

  test "the number of edits is a badge with a full label" do
    Version.update_all(reviewed: false)
    count = Version.unreviewed.count
    get works_path

    assert_select "header a[title='#{count} edits to review'][aria-label='#{count} edits to review']" do
      assert_select "svg.icon"
      assert_select ".versions-badge", text: count.to_s
    end
  end

  test "the script selector shows a letter of each script, on both pages that have it" do
    [ work_lines_path(@work), sanskrit_fragments_path(ids: [ 0 ]) ].each do |path|
      get path

      buttons = css_select("header .script-btn")
      assert_equal %w[द I 𑆯], buttons.map { |button| button.text.strip }, path
      assert_equal %w[Devanagari IAST Sharada], buttons.map { |button| button["title"] }, path
      assert_equal %w[Devanagari IAST Sharada], buttons.map { |button| button["aria-label"] }, path
    end
  end

  # === Export Tests ===

  test "should export work as LaTeX" do
    get export_latex_work_path(@work)
    assert_response :success
    assert_equal "application/x-tex", response.content_type
    assert_match /\\documentclass/, response.body
    assert_match /\\begin\{document\}/, response.body
    assert_match /\\beginnumbering/, response.body
    assert_match /\\endnumbering/, response.body
    assert_match /\\end\{document\}/, response.body
  end

  test "should export work with custom options" do
    get export_latex_work_path(@work), params: {
      script: "devanagari",
      include_apparatus: "false"
    }
    assert_response :success
    assert_equal "application/x-tex", response.content_type
  end

  def file_name = response.headers["Content-Disposition"][/filename="(.*?)"/, 1]

  test "the LaTeX exports of a work without a slug have a name" do
    { "शिवसूत्र" => "work_%d.tex", "शिवसूत्र 1" => "work_%d.tex", "Śivasūtra" => "sivasutra.tex" }.each do |name, expected|
      work = Work.create!(name: name, visibility: :free)

      get export_latex_work_path(work)
      assert_equal expected % work.id, file_name

      post generate_latex_work_path(work)
      assert_equal expected % work.id, file_name
    end
  end

  test "the PDF of a work without a slug has a name" do
    WorksController.any_instance.stubs(:system).with { |*command| File.write(command[-2].sub(/tex\z/, "pdf"), "%PDF") if command.first == "xelatex" }
    work = Work.create!(name: "शिवसूत्र", visibility: :free)
    post generate_pdf_work_path(work), params: { include_bibliography: "false" }

    assert_response :success
    assert_equal "work_#{work.id}.pdf", file_name
  end

  test "the export form names the first and last line of the text, not the lowest and highest id" do
    work = Work.create!(name: "Order", slug: "order")
    first, last = %w[ka kha].map { |text| work.lines.create!(raw_line: text) }
    work.lines.create!(raw_line: "uvāca", position: first.id + 0.5)

    get export_pdf_work_path(work)
    assert_select "small", /from ID #{first.id} to ID #{last.id}/
  end

  # === Index and Show ===

  test "shows works index" do
    get works_path
    assert_response :success
    assert_select "a", text: @work.name
  end

  test "shows work show" do
    get work_path(@work)
    assert_response :success
  end

  test "does not list hidden works in index" do
    get works_path
    assert_response :success
    assert_select "a", text: @hidden_work.name, count: 0
  end

  # === Edit/Update ===

  test "the form lists the categories, and an empty entry" do
    @work.update!(category: "Epics")

    get edit_work_path(@work)
    options = css_select("select[name='work[category]'] option")
    assert_equal [ "", *Work::CATEGORIES ], options.map { |option| option["value"] }
    assert_equal [ "Epics" ], options.select { |option| option["selected"] }.map(&:text)
  end

  test "opens edit work form" do
    get edit_work_path(@work)
    assert_response :success
  end

  test "updates work" do
    patch work_path(@work), params: { work: { name: "Changed Name" } }
    assert_redirected_to work_path(@work)
    @work.reload
    assert_equal "Changed Name", @work.name
  end

  # === Destroy ===

  test "destroys work" do
    # Use premium_work which has no associated lines/lacunae
    assert_difference("Work.count", -1) do
      delete work_path(@premium_work)
    end
    assert_redirected_to works_path
  end

  # === Edit All ===

  test "opens edit all works" do
    get edit_all_works_path
    assert_response :success
  end

  test "edit all names the work that failed and why, and keeps what was typed" do
    patch update_all_works_path, params: { works: {
      @work.id => { name: "Śivasūtra", slug: "", category: "", subcategory: "" },
      @premium_work.id => { name: "", slug: "typed" }
    } }

    assert_response :unprocessable_entity
    assert_select ".flash-alert span", text: "Updated 1 work(s), but 1 failed. Premium Work: Name can't be blank."
    assert_select "input[name='works[#{@premium_work.id}][slug]'][value='typed']"
  end

  test "edit all saves the other works if one fails" do
    patch update_all_works_path, params: { works: { @premium_work.id => { name: "" }, @work.id => { name: "Śivasūtra", category: "Veda" } } }

    assert_equal [ "Śivasūtra", "Veda" ], @work.reload.values_at(:name, :category)
    assert_equal "Premium Work", @premium_work.reload.name
  end

  test "both forms keep a category that is no longer in the list" do
    @work.update_column(:category, "Material from Indonesia")

    { edit_work_path(@work) => "work[category]", edit_all_works_path => "works[#{@work.id}][category]" }.each do |path, name|
      get path
      assert_equal [ "Material from Indonesia" ], css_select("select[name='#{name}'] option[selected]").map { |option| option["value"] }, path
    end
  end
end
