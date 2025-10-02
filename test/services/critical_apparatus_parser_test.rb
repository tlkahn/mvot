require "test_helper"

class CriticalApparatusParserTest < ActiveSupport::TestCase
  # Disable fixtures for this test since it's a pure service test
  self.use_instantiated_fixtures = false
  self.fixture_table_names = []

  test "parses verse_id from heading" do
    markdown = <<~MD
      ## MVT 1.1cd
    MD

    result = CriticalApparatusParser.parse(markdown)
    assert_equal "MVT 1.1cd", result["verse_id"]
  end

  test "parses lemma with devanagari, iast, and translation" do
    markdown = <<~MD
      ### Lemma

      - **Devanāgarī:** परमेशमुखोद्भूतज्ञानचन्द्रमरीचयः
      - **IAST:** parameśa-mukhodbhūta-jñāna-candra-marīcayaḥ
      - **Translation:** The rays of the moon of knowledge, arisen from the mouth of the Supreme Lord
    MD

    result = CriticalApparatusParser.parse(markdown)
    assert_equal "परमेशमुखोद्भूतज्ञानचन्द्रमरीचयः", result["lemma"]["devanagari"]
    assert_equal "parameśa-mukhodbhūta-jñāna-candra-marīcayaḥ", result["lemma"]["iast"]
    assert_equal "The rays of the moon of knowledge, arisen from the mouth of the Supreme Lord", result["lemma"]["translation"]
  end

  test "parses variants table with all columns" do
    markdown = <<~MD
      ### Variants

      | Source | Devanāgarī                   | IAST                                | Translation                                                      |
      | ------ | ---------------------------- | ----------------------------------- | ---------------------------------------------------------------- |
      | RSS    | परमेशमुखोद्गीर्णमुत्तमं मतम् | parameśa-mukhodgīrṇam uttamaṃ matam | The supreme doctrine, uttered from the mouth of the Supreme Lord |
      | SSS    | शिववत्क्रम्बुजोद्भवम्        | śivavat-krambujodbhavam             | That which has arisen from the lotus in Śiva's order/mouth       |
    MD

    result = CriticalApparatusParser.parse(markdown)
    variants = result["variants"]

    assert_equal 2, variants.length
    assert_equal "RSS", variants[0]["source"]["label"]
    assert_equal "परमेशमुखोद्गीर्णमुत्तमं मतम्", variants[0]["reading"]["devanagari"]
    assert_equal "parameśa-mukhodgīrṇam uttamaṃ matam", variants[0]["reading"]["iast"]
    assert_equal "The supreme doctrine, uttered from the mouth of the Supreme Lord", variants[0]["reading"]["translation"]

    assert_equal "SSS", variants[1]["source"]["label"]
    assert_equal "शिववत्क्रम्बुजोद्भवम्", variants[1]["reading"]["devanagari"]
  end

  test "parses numbered notes" do
    markdown = <<~MD
      ### Notes

      1. The vulgate compound *parameśa-mukhodbhūta-jñāna-candra-marīcayaḥ* is entirely replaced in both RSS and SSS versions.
      2. RSS simplifies the ornate imagery into a direct doctrinal statement: *uttamaṃ matam*.
      3. SSS introduces a distinct metaphor involving "Śiva's lotus" (*śivavat-krambuja*).
    MD

    result = CriticalApparatusParser.parse(markdown)
    notes = result["notes"]

    assert_equal 3, notes.length
    assert_equal "N1", notes[0]["id"]
    assert_equal "The vulgate compound *parameśa-mukhodbhūta-jñāna-candra-marīcayaḥ* is entirely replaced in both RSS and SSS versions.", notes[0]["text"]
    assert_equal "N2", notes[1]["id"]
    assert_equal "N3", notes[2]["id"]
  end

  test "parses cross-references with cf. prefix" do
    markdown = <<~MD
      ### Cross-references

      - cf. *AkVīTa* 3a: संसारार्णवमग्नानां — parallel imagery of beings "immersed in the ocean of saṃsāra."
      - cf. *JaĀkhSam*_{GOS} I.Id: विषयार्णवमग्नानां — parallel phrasing of beings "immersed in the ocean of sense-objects."
    MD

    result = CriticalApparatusParser.parse(markdown)
    xrefs = result["cross_references"]

    assert_equal 2, xrefs.length
    assert_equal "AkVīTa", xrefs[0]["work"]
    assert_equal "3a", xrefs[0]["locus"]
    assert_equal "संसारार्णवमग्नानां — parallel imagery of beings \"immersed in the ocean of saṃsāra.\"", xrefs[0]["note"]

    assert_equal "JaĀkhSam*_{GOS}", xrefs[1]["work"]
    assert_equal "I.Id", xrefs[1]["locus"]
    assert_equal "विषयार्णवमग्नानां — parallel phrasing of beings \"immersed in the ocean of sense-objects.\"", xrefs[1]["note"]
  end

  test "parses cross-references without cf. prefix" do
    markdown = <<~MD
      ### Cross-references

      - *SomeWork* 5.2: तत्र च — some note here.
    MD

    result = CriticalApparatusParser.parse(markdown)
    xrefs = result["cross_references"]

    assert_equal 1, xrefs.length
    assert_equal "SomeWork", xrefs[0]["work"]
    assert_equal "5.2", xrefs[0]["locus"]
    assert_equal "तत्र च — some note here.", xrefs[0]["note"]
  end

  test "stops cross-references parsing at next section" do
    markdown = <<~MD
      ### Cross-references

      - cf. *AkVīTa* 3a: संसारार्णवमग्नानां — parallel imagery

      ### Abbreviations

      - **AkVīTa** — *Akṣayavīratāra (or Akṣayavīra Tantra)*
    MD

    result = CriticalApparatusParser.parse(markdown)
    xrefs = result["cross_references"]

    assert_equal 1, xrefs.length
    assert_equal "AkVīTa", xrefs[0]["work"]
  end

  test "parses complete critical apparatus" do
    markdown = <<~MD
      ## MVT 1.1cd

      ### Lemma

      - **Devanāgarī:** परमेशमुखोद्भूतज्ञानचन्द्रमरीचयः
      - **IAST:** parameśa-mukhodbhūta-jñāna-candra-marīcayaḥ
      - **Translation:** The rays of the moon of knowledge, arisen from the mouth of the Supreme Lord

      ### Variants

      | Source | Devanāgarī                   | IAST                                | Translation                                                      |
      | ------ | ---------------------------- | ----------------------------------- | ---------------------------------------------------------------- |
      | RSS    | परमेशमुखोद्गीर्णमुत्तमं मतम् | parameśa-mukhodgīrṇam uttamaṃ matam | The supreme doctrine, uttered from the mouth of the Supreme Lord |
      | SSS    | शिववत्क्रम्बुजोद्भवम्        | śivavat-krambujodbhavam             | That which has arisen from the lotus in Śiva's order/mouth       |

      ### Notes

      1. The vulgate compound *parameśa-mukhodbhūta-jñāna-candra-marīcayaḥ* is entirely replaced in both RSS and SSS versions.
      2. RSS simplifies the ornate imagery into a direct doctrinal statement: *uttamaṃ matam*.
      3. SSS introduces a distinct metaphor involving "Śiva's lotus" (*śivavat-krambuja*).
      4. All three occupy the same pāda (1.1cd), showing full replacement rather than partial interpolation.

      ### Cross-references

      - cf. *AkVīTa* 3a: संसारार्णवमग्नानां — parallel imagery of beings "immersed in the ocean of saṃsāra."
      - cf. *JaĀkhSam*_{GOS} I.Id: विषयार्णवमग्नानां — parallel phrasing of beings "immersed in the ocean of sense-objects."

      ### Abbreviations

      - **AkVīTa** — *Akṣayavīratāra (or Akṣayavīra Tantra)*; locus "3a" marks pāda or passage.
      - **JaĀkhSam** — *Jaiminīyāśākhā Saṃhitā*; cited in the Gaekwad's Oriental Series edition.
      - **GOS** — *Gaekwad's Oriental Series*; critical edition series published in Baroda.
    MD

    result = CriticalApparatusParser.parse(markdown)

    assert_equal "MVT 1.1cd", result["verse_id"]
    assert_not_nil result["lemma"]
    assert_equal 2, result["variants"].length
    assert_equal 4, result["notes"].length
    assert_equal 2, result["cross_references"].length
  end

  test "returns empty hash for blank input" do
    result = CriticalApparatusParser.parse("")
    assert_equal({}, result)

    result = CriticalApparatusParser.parse(nil)
    assert_equal({}, result)
  end

  test "handles missing sections gracefully" do
    markdown = <<~MD
      ## MVT 1.1cd

      ### Lemma

      - **IAST:** parameśa-mukhodbhūta-jñāna-candra-marīcayaḥ
    MD

    result = CriticalApparatusParser.parse(markdown)

    assert_equal "MVT 1.1cd", result["verse_id"]
    assert_not_nil result["lemma"]
    assert_nil result["variants"]
    assert_nil result["notes"]
    assert_nil result["cross_references"]
  end

  test "parses cross-references with complex locus containing en-dash and subscript" do
    markdown = <<~MD
      ## MVT 1.3a

      ### Cross-references

      - cf. *TaĀl*_{KSTS} 13.347cd–348: — parallel discussion of the same doctrinal motif.

      ### Abbreviations

      - **TaĀl** — *Tantrāloka* (by Abhinavagupta).
      - **KSTS** — *Kashmir Series of Texts and Studies* (Srinagar); the standard critical edition series in which *Tantrāloka* was published.
    MD

    result = CriticalApparatusParser.parse(markdown)
    xrefs = result["cross_references"]

    assert_equal 1, xrefs.length
    assert_equal "TaĀl*_{KSTS}", xrefs[0]["work"]
    assert_equal "13.347cd–348", xrefs[0]["locus"]
    assert_equal "— parallel discussion of the same doctrinal motif.", xrefs[0]["note"]
  end

  test "returns empty array for cross-references missing colon separator" do
    markdown = <<~MD
      ### Cross-references

      - cf. *TaĀl*_{KSTS} 13.347cd–348 — parallel discussion (missing colon)
    MD

    result = CriticalApparatusParser.parse(markdown)
    xrefs = result["cross_references"]

    # Parser should return empty array and log warning when colon is missing
    assert_equal [], xrefs
  end
end
