require "test_helper"
require Rails.root.join("lib/scripts/a9_pages_8_to_10")

class A9Pages8To10Test < ActiveSupport::TestCase
  BASE = {
    "1.35" => "madhyanāḍī madhyasaṃsthā bisasūtrābharūpayā / dhyātāntarvyomayā devyā tayā devaḥ prakāśate",
    "1.37" => "dhāmāntaḥkṣobhasambhūtasūkṣmāgnitilakākṛtim / binduṃ śikhānte hṛdaye layānte dhyāyato layaḥ",
    "1.38" => "anāhate pātrakarṇe 'bhagnaśabde sariddrute / śabdabrahmaṇi niṣṇātaḥ param brahmādhigacchati",
    "1.40" => "yasya kasyāpi varṇasya pūrvāntāv anubhāvayet / śūnyayā śūnyabhūto 'sau śūnyākāraḥ pumān bhavet",
    "1.42" => "piṇḍamantrasya sarvasya sthūlavarṇakrameṇa tu / ardhendubindunādāntaḥ śūnyoccārād bhavec chivaḥ",
    "1.43" => "nijadehe sarvadikkaṃ yugapad bhāvayed viyat / nirvikalpamanās tasya viyat sarvam pravartate",
    "1.45" => "pṛṣṭaśūnyaṃ mūlaśūnyaṃ hṛcchūnyam bhāvayet sthiram / yugapan nirvikalpatvān nirvikalpodayas tataḥ",
    "1.46" => "tanūdeśe śūnyataiva kṣaṇamātraṃ vibhāvayet / nirvikalpaṃ nirvikalpo nirvikalpasvarūpabhāk"
  }.freeze

  READINGS = [
    [ "1.35", "prakāśate", "prakāśyate", "p008.l01", "Passive for the middle." ],
    [ "1.37", "sambhūta", "saṃbhūta", "p008.l04", nil ],
    [ "1.38", "karṇe 'bhagna", "karṇebhagna", "p008.l07", "No avagraha." ],
    [ "1.38", "param", "paraṃ", "p008.l08", nil ],
    [ "1.40", "bhūto 'sau", "bhūtosau", "p009.l03", "No avagraha." ],
    [ "1.42", "ardhendubindunādāntaḥ śūnyoccārād", "ardhendubindunādāntaśūnyoccārād", "p009.l07-l08",
      "No visarga: one compound, ardhendu-bindu-nāda-anta-śūnya-uccārāt, \"from the utterance of the half-moon, point, resonance, (its) end and the void\"." ],
    [ "1.43", "sarvam", "sarvaṃ", "p009.l10", nil ],
    [ "1.43", "pravartate", "pravartayet", "p009.l10", "Causative optative. The editor read ye and a final t on the crop." ],
    [ "1.45", "hṛcchūnyam", "hṛcchūnyaṃ", "p010.l03", nil ],
    [ "1.46", "tanūdeśe", "tanūddeśe", "p010.l05", "dd: tanu-uddeśe, \"in a spot of the body\"." ]
  ].freeze

  WRONG = { iast: "praṇavādisamuccārāt plutānte śūnyabhāvānāt / śūnyayā parayā śaktyā śūnyatām eti bhairavi",
            raw_line: "प्रणवादिसमुच्चारात् प्लुतान्ते शून्यभावानात् / शून्यया परया शक्त्या शून्यताम् एति भैरवि",
            sharada: "𑆥𑇀𑆫𑆟𑆮𑆳𑆢𑆴𑆱𑆩𑆶𑆖𑇀𑆖𑆳𑆫𑆳𑆠𑇀 𑆥𑇀𑆬𑆶𑆠𑆳𑆤𑇀𑆠𑆼 𑆯𑆷𑆤𑇀𑆪𑆨𑆳𑆮𑆳𑆤𑆳𑆠𑇀 / 𑆯𑆷𑆤𑇀𑆪𑆪𑆳 𑆥𑆫𑆪𑆳 𑆯𑆑𑇀𑆠𑇀𑆪𑆳 𑆯𑆷𑆤𑇀𑆪𑆠𑆳𑆩𑇀 𑆍𑆠𑆴 𑆨𑆽𑆫𑆮𑆴" }.freeze
  RIGHT = { iast: WRONG[:iast].sub("bhāvānāt", "bhāvanāt"),
            raw_line: WRONG[:raw_line].sub("भावानात्", "भावनात्"),
            sharada: WRONG[:sharada].sub("𑆨𑆳𑆮𑆳𑆤𑆳𑆠𑇀", "𑆨𑆳𑆮𑆤𑆳𑆠𑇀") }.freeze

  setup do
    @editor = users(:verified_user)
    @work = Work.create!(name: "Vijñānabhairava", slug: "vijnanabhairava")
    @a9 = manuscript("A9")
    manuscript("B28")
    BASE.each { |verse, iast| add_line(verse, iast) }
    @line = add_line("1.39", WRONG[:iast], **WRONG.except(:iast))
    add_segment(1, "प्रणवादिसमुच्चारात्", [ "प्रणव", "प्रणव", "noun; masculine", "the syllable om" ])
    add_segment(2, "प्लुतान्ते", [ "प्लुत", "प्लुत", "adjective; past participle", "prolonged; extended" ], [ "अन्ते", "अन्त", "locative singular", "at the end; in the end" ])
    add_segment(3, "शून्यभावानात्", [ "शून्य", "शून्य", "adjective", "empty; void; nothingness" ], [ "भावानात्", "भावान", "masculine noun; ablative singular", "from the state; from the experience" ])
    word("भावानात्").update!(iast: "bhāvānāt", sharada: "𑆨𑆳𑆮𑆳𑆤𑆳𑆠𑇀")
    stub_transliteration
  end

  test "a run without APPLY shows the changes and saves nothing" do
    before = data
    ok, output = run_script(apply: false)

    assert ok
    assert_equal 10, output.scan(/^NEW /).size
    assert_equal 4, output.scan(/^CHANGE /).size
    READINGS.each { |verse, *texts| assert_match(/A9 #{verse}: .*#{Regexp.escape(texts[1])}/, output) }
    assert_match(/Nothing saved. Run again with APPLY=yes/, output)
    assert_equal before, data
  end

  test "the readings are added" do
    ok, output = run_script

    assert ok, output
    fields = @a9.readings.includes(:line).order(:id).map { |r| [ r.line.locus.delete_prefix("VBT "), r.lemma_text, r.reading_text, r.folio_reference, r.editorial_notes ] }
    assert_equal READINGS, fields
    assert_equal [ %w[certain primary] ], @a9.readings.map { |r| [ r.certainty, r.witness_type ] }.uniq
    assert_equal 10, Reading.where(manuscript: @work.manuscripts).count
  end

  test "the note on pluta is added to that word only" do
    others = @line.originals.flat_map(&:items).reject { |item| item.form.in?(%w[प्लुत भावानात्]) }.to_h { |item| [ item.id, item.attributes ] }
    run_script

    note = word("प्लुत").notes
    assert note.start_with?("pluta: past participle of √plu"), note
    assert note.end_with?("(ardhendu, bindu, nāda, nādānta) continue the method."), note
    assert_equal others, Item.find(others.keys).to_h { |item| [ item.id, item.attributes ] }
  end

  test "the slip in the base text is corrected in the line, the segment and the word" do
    segment, word = word("भावानात्").original, word("भावानात्")
    run_script

    assert_equal RIGHT, @line.reload.slice(:iast, :raw_line, :sharada).symbolize_keys
    assert_equal "शून्यभावनात्", segment.reload.original
    expected = { form: "भावनात्", lemma: "भावन", iast: "bhāvanāt", sharada: "𑆨𑆳𑆮𑆤𑆳𑆠𑇀", pos: "noun", gram: "neuter noun; ablative singular", gloss: "from contemplating; from the contemplation" }
    assert_equal expected, word.reload.slice(*expected.keys).symbolize_keys
    assert_match(/GRETIL prints śūnyabhāvānāt/, word.notes)
    assert_match(/B28 .*not checked/, word.notes)
    assert_match(/bhāvanāyāḥ/, word.notes)
  end

  test "the history names the editor" do
    old = Version.ids
    run_script(email: " Verified@example.com ")

    versions = Version.where.not(id: old)
    assert_operator versions.count, :>=, 14
    assert_equal [ @editor.id ], versions.distinct.pluck(:user_id)
  end

  test "only the new versions get the name" do
    line = line_at("1.35")
    line.update!(translation_en: "changed before")
    run_script

    assert_nil line.versions.find_by(event: "update").user
  end

  test "it does not save without a known editor" do
    before = data

    [ nil, "", "nobody@example.com" ].each do |email|
      ok, output = run_script(email: email)
      assert_not ok
      assert_match(/Nothing saved: .*EDITOR_EMAIL/, output)
    end
    assert_equal before, data
  end

  test "a second run changes nothing" do
    run_script
    before = data
    ok, output = run_script

    assert ok
    assert_no_match(/^(NEW|CHANGE|CONFLICT)/, output)
    assert_equal 14, output.scan(/^DONE /).size
    assert_match(/Nothing to do\./, output)
    assert_equal before, data
  end

  test "readings of other manuscripts and other witness types are no conflict" do
    add_reading("1.35", "prakāśate", "prakāśete", manuscript: @work.manuscripts.find { |m| m.siglum == "B28" })
    add_reading("1.35", "prakāśate", "prakāśante", witness_type: "marginal")

    ok, output = run_script
    assert ok, output
  end

  CONFLICTS = {
    "another reading for the lemma" => [ /A9 1\.35.*prakāśante/, -> { add_reading("1.35", "prakāśate", "prakāśante") } ],
    "the same reading with another line id" => [ /A9 1\.35.*folio_reference.*p007\.l01/, -> { add_reading("1.35", "prakāśate", "prakāśyate", folio_reference: "p007.l01", editorial_notes: "Passive for the middle.") } ],
    "a lemma that is not in the base" => [ /VBT 1\.46.*tanūdeśe/, -> { edit_line("1.46", iast: "tanudeśe") } ],
    "a missing verse" => [ /VBT 1\.43/, -> { line_at("1.43").destroy! } ],
    "a base line with neither form" => [ /VBT 1\.39.*śūnyabhāvānāt.*śūnyabhāvanāt/, -> { edit_line("1.39", iast: "śūnyabhāvāt") } ],
    "a corrected line with the old Devanagari" => [ /VBT 1\.39.*raw_line/, -> { edit_line("1.39", iast: RIGHT[:iast]) } ],
    "a missing segment" => [ /VBT 1\.39.*शून्यभावानात्/, -> { word("भावानात्").original.destroy! } ],
    "a missing word" => [ /VBT 1\.39.*प्लुत/, -> { word("प्लुत").destroy! } ],
    "another note on pluta" => [ /प्लुत.*notes.*my own/, -> { word("प्लुत").update!(notes: "my own") } ],
    "another note on the corrected word" => [ /भाव.*notes.*my own/, -> { word("भावानात्").update!(notes: "my own") } ],
    "another gloss of the corrected word" => [ /भाव.*gloss.*from being/, -> { word("भावानात्").update!(gloss: "from being") } ],
    "a stopped transliteration service" => [ /VBT 1\.39.*Transliteration service is unavailable/, -> { TransliterationService.any_instance.stubs(:healthy?).returns(false) } ],
    "a missing manuscript" => [ /no manuscript A9/, -> { @a9.destroy! } ]
  }.freeze

  test "a conflict is named, and nothing is saved" do
    CONFLICTS.each do |name, (message, change)|
      ActiveRecord::Base.transaction do
        stub_transliteration
        instance_exec(&change)
        before = data
        ok, output = run_script

        assert_not ok, name
        assert_match(/^CONFLICT .*#{message}/, output, name)
        assert_match(/Nothing saved: solve the conflicts first/, output, name)
        assert_equal before, data, name
        assert_equal output[/^CONFLICT.*/], run_script(apply: false).last[/^CONFLICT.*/], name
        raise ActiveRecord::Rollback
      end
    end
  end

  test "a line without Śāradā is a conflict" do
    TransliterationService.any_instance.stubs(:transliterate).with(RIGHT[:iast], from: "IAST", to: "Sharada").raises(TransliterationService::TransliterationError)
    ok, output = run_script

    assert_not ok
    assert_match(/^CONFLICT .*VBT 1\.39.*sharada/, output)
  end

  test "an error while saving undoes everything" do
    before = data
    readings = A9Pages8To10::READINGS[..-2] + [ [ "1.46", "tanūdeśe", "", "p010.l05" ] ]

    stub_const(A9Pages8To10, :READINGS, readings) do
      assert_raises(ActiveRecord::RecordInvalid) { run_script }
    end
    assert_equal before, data
  end

  test "what is saved is what was shown, also if the service stops in between" do
    TransliterationService.any_instance.stubs(:healthy?).returns(true, false)
    ok, output = run_script

    assert ok, output
    assert_equal RIGHT[:raw_line], @line.reload.raw_line
  end

  test "every lemma is once in its base line" do
    A9Pages8To10::READINGS.each { |verse, lemma,| assert_equal 1, BASE.fetch(verse).scan(lemma).size, "#{verse} #{lemma}" }
  end

  private

  def run_script(apply: true, email: @editor.email)
    ok = nil
    output, = capture_io { ok = A9Pages8To10.new.run(apply: apply, editor_email: email) }
    [ ok, output ]
  end

  # Every value in the tables that the script may write to
  def data
    [ Line, Original, Item, Reading, Version ].map { |model| model.order(:id).map(&:attributes) }
  end

  def manuscript(siglum)
    @work.manuscripts.create!(title: siglum).tap { |ms| ms.add_identifier(type: "siglum", value: siglum) && ms.save! }
  end

  def add_line(verse, iast, raw_line: iast, **fields)
    @work.lines.create!(locus: "VBT #{verse}", iast: iast, raw_line: raw_line, skip_iast_sync: true, **fields)
  end

  def add_segment(seq, text, *words)
    segment = @line.originals.create!(seq: seq, original: text)
    words.each.with_index(1) { |(form, lemma, gram, gloss), i| segment.items.create!(seq: i, form: form, lemma: lemma, pos: "noun", gram: gram, gloss: gloss) }
  end

  def word(form) = Item.joins(:original).find_by!(form: form, originals: { line_id: @line.id })

  def stub_transliteration
    TransliterationService.any_instance.stubs(:healthy?).returns(true)
    { "Devanagari" => :raw_line, "Sharada" => :sharada }.each do |script, field|
      TransliterationService.any_instance.stubs(:transliterate).with(RIGHT[:iast], from: "IAST", to: script).returns(RIGHT[field])
    end
  end

  def line_at(verse) = @work.lines.find_by!(locus: "VBT #{verse}")

  def edit_line(verse, **fields) = line_at(verse).update!(skip_iast_sync: true, **fields)

  def add_reading(verse, lemma, text, manuscript: @a9, **fields)
    line_at(verse).readings.create!(manuscript: manuscript, lemma_text: lemma, reading_text: text, **fields)
  end
end
