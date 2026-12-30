# The grammar of a word as dictionaries write it. The analysis has it in many wordings, so only common terms are
# shortened, and what is not known stays as it is.
module GrammarTerms
  SHORT = {
    "past passive participle" => "ppp.", "masculine" => "m.", "feminine" => "f.", "neuter" => "n.",
    "nominative" => "nom.", "accusative" => "acc.", "instrumental" => "instr.", "dative" => "dat.", "ablative" => "abl.",
    "genitive" => "gen.", "locative" => "loc.", "vocative" => "voc.", "singular" => "sg.", "dual" => "du.", "plural" => "pl.",
    "first person" => "1.", "1st person" => "1.", "second person" => "2.", "2nd person" => "2.", "third person" => "3.", "3rd person" => "3.",
    "present" => "pres.", "optative" => "opt.", "imperative" => "ipv.", "imperfect" => "impf.", "indicative" => "ind.",
    "active" => "act.", "passive" => "pass.", "causative" => "caus.", "participle" => "part.", "absolutive" => "abs.",
    "adjective" => "adj.", "adverb" => "adv.", "pronoun" => "pron.", "conjunction" => "conj.", "indeclinable" => "indecl.", "compound" => "cpd."
  }.freeze
  TERM = /\b(?:#{Regexp.union(SHORT.keys).source})\b\.?/i
  GENDER = /\b(?:masculine|feminine|neuter)\b/i

  def self.short(pos, gram)
    pos, gram = pos.to_s, gram.to_s
    terms = says?(gram, pos) ? [ gram ] : says?(pos, gram) ? [ pos ] : [ pos, gram ]
    # Only a noun has nothing but a gender
    terms.compact_blank.join(" ").gsub(/(#{GENDER}) noun(?=[;,]|\z)/i, '\1').gsub(TERM) { |term| SHORT.fetch(term.downcase.delete_suffix(".")) }
         .gsub(/(?<![\w.])([mfn]\.)[;,] (?=(?:nom|acc|instr|dat|abl|gen|loc|voc)\.)/, '\1 ')
  end

  def self.says?(text, term)
    return true if term.casecmp?("noun") && text.match?(GENDER)

    text.downcase.include?(term.downcase) && text.match?(/\b#{Regexp.escape(term)}\b/i)
  end
  private_class_method :says?
end
