require "test_helper"

class ReadingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @reading = readings(:orthographic_variant)
    @line = lines(:one)
  end

  test "should get index for line" do
    get line_readings_path(@line)
    assert_response :success
  end

  test "should get new" do
    get new_line_reading_path(@line)
    assert_response :success
  end

  test "should get show" do
    # Create a fresh reading with properly structured data
    reading = Reading.create!(
      manuscript: @reading.manuscript,
      line: @line,
      lemma_text: "टेस्ट",
      reading_text: "टेस्टम्",
      certainty: "certain",
      witness_type: "primary",
      scripts: { "iast" => "test" },
      pdf_link: { "url" => "skim:///test.pdf", "page" => 1 }
    )
    get reading_path(reading)
    assert_response :success
  end

  test "should get edit" do
    get edit_reading_path(@reading)
    assert_response :success
  end

  test "saving a reading leads to the readings of the verse, wherever the edit began" do
    manuscript_readings = readings_manuscript_path(@reading.manuscript, witness: "B28")
    get edit_reading_path(@reading), headers: { "Referer" => "http://www.example.com#{manuscript_readings}" }
    assert_select "input[name=return_to]", false

    patch reading_path(@reading), params: { reading: { reading_text: "changed" }, return_to: manuscript_readings }
    assert_redirected_to line_readings_path(@reading.line)
  end

  test "should create reading with JSON string fields" do
    pdf_link_json = '{"url": "skim:///test.pdf", "page": 5, "point": [100, 200]}'
    scripts_json = '{"iast": "testaṃ"}'

    assert_difference("Reading.count") do
      post line_readings_path(@line), params: {
        reading: {
          manuscript_id: @reading.manuscript_id,
          lemma_text: "टेस्ट",
          reading_text: "टेस्टम्",
          certainty: "certain",
          witness_type: "primary",
          pdf_link: pdf_link_json,
          scripts: scripts_json
        }
      }
    end

    created_reading = Reading.last
    # pdf_link should be stored as a hash, not a string
    assert_kind_of Hash, created_reading.pdf_link
    assert_equal "skim:///test.pdf", created_reading.pdf_link["url"]
    assert_equal 5, created_reading.pdf_link["page"]
    assert_equal [ 100, 200 ], created_reading.pdf_link["point"]

    # scripts should also be a hash
    assert_kind_of Hash, created_reading.scripts
    assert_equal "testaṃ", created_reading.scripts["iast"]
  end

  test "should update reading with JSON string fields and not double-stringify" do
    pdf_link_json = '{"url": "skim:///updated.pdf", "page": 10, "point": [300, 400]}'

    patch reading_path(@reading), params: {
      reading: {
        pdf_link: pdf_link_json
      }
    }

    assert_redirected_to line_readings_path(@reading.line)

    @reading.reload
    # pdf_link should be stored as a hash, not a double-stringified string
    assert_kind_of Hash, @reading.pdf_link
    assert_equal "skim:///updated.pdf", @reading.pdf_link["url"]
    assert_equal 10, @reading.pdf_link["page"]
    assert_equal [ 300, 400 ], @reading.pdf_link["point"]
  end

  test "should handle empty JSON fields" do
    patch reading_path(@reading), params: {
      reading: {
        pdf_link: "",
        scripts: ""
      }
    }

    assert_redirected_to line_readings_path(@reading.line)
  end

  test "should handle all JSONB fields" do
    lemma_context_json = '{"preceding_text": "foo", "following_text": "bar"}'
    textual_features_json = '{"type": "substantive"}'
    apparatus_notes_json = '{"note": "test note"}'
    collation_data_json = '{"variant_type": "orthographic"}'
    images_json = '{"urls": ["https://example.com/img.jpg"]}'

    patch reading_path(@reading), params: {
      reading: {
        lemma_context: lemma_context_json,
        textual_features: textual_features_json,
        apparatus_notes: apparatus_notes_json,
        collation_data: collation_data_json,
        images: images_json
      }
    }

    assert_redirected_to line_readings_path(@reading.line)

    @reading.reload
    assert_kind_of Hash, @reading.lemma_context
    assert_equal "foo", @reading.lemma_context["preceding_text"]

    assert_kind_of Hash, @reading.textual_features
    assert_equal "substantive", @reading.textual_features["type"]

    assert_kind_of Hash, @reading.apparatus_notes
    assert_equal "test note", @reading.apparatus_notes["note"]

    assert_kind_of Hash, @reading.collation_data
    assert_equal "orthographic", @reading.collation_data["variant_type"]

    assert_kind_of Hash, @reading.images
    assert_equal [ "https://example.com/img.jpg" ], @reading.images["urls"]
  end

  test "should handle invalid JSON gracefully" do
    # Invalid JSON should be left as-is (model validation will catch it if needed)
    patch reading_path(@reading), params: {
      reading: {
        pdf_link: "not valid json {"
      }
    }

    # The update should still redirect (the invalid JSON is passed through)
    # Depending on database constraints, this might fail or store as string
    # The key is that it doesn't raise an exception
    assert_response :redirect
  end

  test "pdf_link should not be double-stringified after multiple edits" do
    # First update
    pdf_link_json = '{"url": "skim:///test.pdf", "page": 1}'
    patch reading_path(@reading), params: {
      reading: { pdf_link: pdf_link_json }
    }

    @reading.reload
    assert_kind_of Hash, @reading.pdf_link

    # Simulate what the form does: JSON.pretty_generate the hash
    form_value = JSON.pretty_generate(@reading.pdf_link)

    # Second update with the form-generated value
    patch reading_path(@reading), params: {
      reading: { pdf_link: form_value }
    }

    @reading.reload
    # Should still be a hash, not a string
    assert_kind_of Hash, @reading.pdf_link
    assert_equal "skim:///test.pdf", @reading.pdf_link["url"]
    assert_equal 1, @reading.pdf_link["page"]
  end

  test "should destroy reading" do
    assert_difference("Reading.count", -1) do
      delete reading_path(@reading)
    end

    assert_redirected_to line_readings_path(@reading.line)
  end

  test "the JSON of a reading has its note as safe HTML" do
    patch reading_path(@reading, format: :json), params: { reading: { editorial_notes: "- one\n- two\n\n<script>alert(1)</script>" } }

    html = Nokogiri::HTML5.fragment(response.parsed_body["editorial_notes_html"].to_s)
    assert_equal %w[one two], html.css("ul li").map(&:text)
    assert_empty html.css("script")
  end

  test "readings are adopted, and notes generated, only from the console" do
    get line_readings_path(@line)

    assert_empty css_select(".readings-table th").map { |th| th.text.strip } & [ "Adopt", "AI Notes" ]
    assert_empty Rails.application.routes.routes.map(&:name).compact.grep(/adopt|generate_editorial/)
  end

  test "an adopted reading keeps its tick, its colour and its place in the verse" do
    @line.skip_iast_sync = true
    @line.update!(iast: "जगद् श्रुतं मग्नानां")
    @line.adopt_variant!(@reading.lemma_text, @reading.reading_text)
    get line_readings_path(@line)

    assert_select "tr.adopted-variant", count: 1 do
      assert_select ".reading-text", text: /श्रुतम्/
      assert_select ".adopted-badge", text: "✓"
    end
    assert_select ".line-iast", text: "जगद् श्रुतम् मग्नानां"
  end

  test "notes and diff are panels below the reading, opened from each witness" do
    get line_readings_path(@line)
    witnesses = [ @reading, readings(:kashmir_orthographic_variant) ]

    assert_empty css_select(".readings-table th").map { |th| th.text.strip } & [ "Diff", "Editorial Notes" ]
    diffs = witnesses.map { |witness| css_select("#reading-#{witness.id} [title=Diff]").first["aria-controls"] }
    assert_equal 1, diffs.uniq.size
    assert_select "tr[hidden] ##{diffs.first}[hidden] .diff-added", text: "म"
    witnesses.each do |witness|
      controls = css_select("#reading-#{witness.id} [title='Editorial notes']").first["aria-controls"]
      assert_select "tr[hidden] ##{controls}[hidden]", text: /#{witness.siglum}/
    end
    assert_select ".witness--noted", count: 2
    assert_select "#reading-#{witnesses.last.id}.witness--noted", text: /has a note/
  end

  test "each lemma is shown once, in its colour, above its readings" do
    get line_readings_path(@line)

    assert_equal %w[Reading Witnesses], css_select(".readings-table thead th").map(&:text)
    rows = css_select(".readings-table tr:not([hidden])").drop(1).map { |row| row.at_css("th, .reading-text").text.squish }
    lemma = rows.index("श्रुतं")
    assert_equal [ "श्रुतम्", "श्रुतो(?!)" ], rows[lemma + 1, 2].sort
    assert_equal 1, rows.count("श्रुतं")
    colours = css_select(".readings-table th .lemma-highlight").map { |heading| heading["class"][/lemma-color-\d+/] }
    assert_equal @line.unique_lemmas_by_iast_position.size, colours.uniq.size
  end

  test "all readings have the same layout, without a line" do
    get readings_path

    assert_response :success
    assert_select ".readings-table th .lemma-highlight", count: Reading.distinct.count(:lemma_text)
    assert_select ".witness", count: Reading.count
  end
end
