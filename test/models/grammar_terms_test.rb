require "test_helper"

class GrammarTermsTest < ActiveSupport::TestCase
  test "common terms are shortened, and the rest stays as it is" do
    {
      [ "noun", "masculine noun; nominative singular" ] => "m. nom. sg.",
      [ "noun", "neuter noun; nominative/accusative singular" ] => "n. nom./acc. sg.",
      [ "noun", "feminine noun" ] => "f.",
      [ "adjective", "feminine nominative singular" ] => "adj. f. nom. sg.",
      [ "verb", "third person singular optative, active" ] => "verb 3. sg. opt., act.",
      [ "verb", "3rd person plural present indicative" ] => "verb 3. pl. pres. ind.",
      [ "participle", "past passive participle; masculine singular" ] => "ppp.; m. sg.",
      [ "noun", "neuter noun; in compound (as first member)" ] => "n.; in cpd. (as first member)",
      [ "adjective", "in the beginning; foremost" ] => "adj. in the beginning; foremost",
      [ "n", "m.sg.nom" ] => "n m.sg.nom"
    }.each { |(pos, gram), short| assert_equal short, GrammarTerms.short(pos, gram) }
  end

  test "the part of speech is left out if the grammar says it, and the other way round" do
    assert_equal "indecl.", GrammarTerms.short("indeclinable", "indeclinable")
    assert_equal "emphatic particle", GrammarTerms.short("particle", "emphatic particle")
    assert_equal "indecl. particle", GrammarTerms.short("indeclinable particle", "particle")
    assert_equal "n. acc. sg.", GrammarTerms.short("noun", "neuter accusative singular")
    assert_equal "adv.", GrammarTerms.short("adverb", "")
    assert_equal "", GrammarTerms.short(nil, nil)
  end
end
