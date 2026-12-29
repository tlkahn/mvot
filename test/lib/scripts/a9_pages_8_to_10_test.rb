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

  setup do
    @editor = users(:verified_user)
    @work = Work.create!(name: "Vijñānabhairava", slug: "vijnanabhairava")
    @a9 = manuscript("A9")
    manuscript("B28")
    BASE.each { |verse, iast| add_line(verse, iast) }
  end

  test "a run without APPLY shows the changes and saves nothing" do
    before = data
    ok, output = run_script(apply: false)

    assert ok
    assert_equal 10, output.scan(/^NEW /).size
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

  test "the history names the editor" do
    old = Version.ids
    run_script(email: " Verified@example.com ")

    versions = Version.where.not(id: old)
    assert_operator versions.count, :>=, 10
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
    assert_equal 10, output.scan(/^DONE .*A9/).size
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
    "a missing manuscript" => [ /no manuscript A9/, -> { @a9.destroy! } ]
  }.freeze

  test "a conflict is named, and nothing is saved" do
    CONFLICTS.each do |name, (message, change)|
      ActiveRecord::Base.transaction do
        instance_exec(&change)
        before = data
        ok, output = run_script

        assert_not ok, name
        assert_match(/^CONFLICT .*#{message}/, output, name)
        assert_match(/Nothing saved: solve the conflicts first/, output, name)
        assert_equal before, data, name
        raise ActiveRecord::Rollback
      end
    end
  end

  test "an error while saving undoes everything" do
    before = data
    readings = A9Pages8To10::READINGS[..-2] + [ [ "1.46", "tanūdeśe", "", "p010.l05" ] ]

    stub_const(A9Pages8To10, :READINGS, readings) do
      assert_raises(ActiveRecord::RecordInvalid) { run_script }
    end
    assert_equal before, data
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

  def line_at(verse) = @work.lines.find_by!(locus: "VBT #{verse}")

  def edit_line(verse, **fields) = line_at(verse).update!(skip_iast_sync: true, **fields)

  def add_reading(verse, lemma, text, manuscript: @a9, **fields)
    line_at(verse).readings.create!(manuscript: manuscript, lemma_text: lemma, reading_text: text, **fields)
  end
end
